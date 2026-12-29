{ lib, ... }:

{
  programs.starship = {
    enable = true;
    settings = {
      format = "$all$custom$character";
      custom = {
        awake = {
          when = "test -f \"$XDG_RUNTIME_DIR/no-lock\"";
          symbol = "☀️ ";
          style = "bold yellow";
          format = "[$symbol]($style)";
        };
        insomnia = {
          when = "test -f \"$XDG_RUNTIME_DIR/no-suspend\" -a ! -f \"$XDG_RUNTIME_DIR/no-lock\"";
          symbol = "🌙 ";
          style = "bold blue";
          format = "[$symbol]($style)";
        };
      };
    };
  };
  # 内部でwhenを叩く時nuよりshを使わせた方が、全体として25msくらい早い
  programs.nushell.extraConfig = lib.mkAfter ''
    $env.STARSHIP_SHELL = "sh"
  '';
}
