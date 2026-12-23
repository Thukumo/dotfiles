{ pkgs, ... }:

let
  # 既存の mipsfmt / mac-mips は文字列リテラル内のカンマや # を書き換えるため、
  # リテラルを保ったまま整形する簡易フォーマッタを同梱する。
  mipsfmt = pkgs.runCommand "mipsfmt" { nativeBuildInputs = [ pkgs.makeWrapper ]; } ''
    set -euo pipefail
    mkdir -p $out/bin
    makeWrapper ${pkgs.python3}/bin/python3 $out/bin/mipsfmt \
      --add-flags ${./mipsfmt.py}

    # 文字列リテラルを壊さず、2 回かけても変わらないこと
    cat > in.asm <<'EOF'
    .data
    s: .asciiz "a, b # c \" d"
    .text
    li $t0,1 # x
    EOF
    $out/bin/mipsfmt < in.asm > out.asm
    grep -F 's: .asciiz "a, b # c \" d"' out.asm > /dev/null
    $out/bin/mipsfmt < out.asm | diff out.asm -
  '';
in
{
  home.packages = [
    mipsfmt
    pkgs.mars-mips
  ];

  programs.nixvim = {
    # .mips / .spim も通常の asm として扱う
    filetype.extension = {
      mips = "asm";
      spim = "asm";
    };

    plugins.conform-nvim = {
      enable = true;
      settings = {
        formatters_by_ft.asm = [ "mipsfmt" ];
        formatters.mipsfmt.command = "${mipsfmt}/bin/mipsfmt";
        format_on_save = {
          timeout_ms = 5000;
          lsp_format = "never";
        };
        notify_no_formatters = false;
      };
    };

    plugins.lint = {
      enable = true;
      lintersByFt.asm = [ "mars" ];
      customLinters.mars = {
        cmd = "${pkgs.mars-mips}/bin/Mars";
        args = [
          "nc"
          "a"
        ];
        stdin = false;
        stream = "stdout";
        parser = ''
          function(output)
            local diagnostics = {}
            for line, col, message in output:gmatch("Error in .- line (%d+) column (%d+): ([^\r\n]*)") do
              table.insert(diagnostics, {
                lnum = tonumber(line) - 1,
                col = tonumber(col) - 1,
                message = message,
                severity = vim.diagnostic.severity.ERROR,
                source = "mars",
              })
            end
            return diagnostics
          end
        '';
      };
    };
  };
}
