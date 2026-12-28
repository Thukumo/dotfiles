{ pkgs, ... }:
let
  # home-manager の tirith モジュールに nushell 統合が入るまでの生成。
  # tirith init --shell nu が展開するフックを Nix store に出して source する。
  nushellInit =
    pkgs.runCommand "tirith-nushell-init"
      {
        nativeBuildInputs = [ pkgs.tirith ];
      }
      ''
        export HOME="$TMPDIR/home"
        export XDG_CONFIG_HOME="$TMPDIR/xdg-config"
        export XDG_STATE_HOME="$TMPDIR/xdg-state"
        export XDG_CACHE_HOME="$TMPDIR/xdg-cache"
        export XDG_DATA_HOME="$out/share"
        mkdir -p "$out" "$HOME" "$XDG_CONFIG_HOME" "$XDG_STATE_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
        tirith init --shell nu > "$out/init.nu"
      '';
in
{
  programs.tirith.enable = true;
  programs.nushell.extraConfig = ''
    source ${nushellInit}/init.nu
  '';
}
