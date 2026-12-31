{
  lib,
  myLib,
  config,
  pkgs,
  ...
}:
let
  # デスクトップ操作MCP。
  computerUseLinux = pkgs.stdenvNoCC.mkDerivation {
    pname = "computer-use-linux";
    version = "0.7.67";

    src = pkgs.fetchurl {
      url = "https://github.com/agent-sh/computer-use-linux/releases/download/v0.7.67/computer-use-linux-x86_64-unknown-linux-musl";
      hash = "sha256-F/NfNtk7vWIFR31UIKq1b4w/usfw+kExQisa6O3oUro=";
    };
    indicator = pkgs.fetchurl {
      url = "https://github.com/agent-sh/computer-use-linux/releases/download/v0.7.67/computer-use-linux-indicator-x86_64-unknown-linux-musl";
      hash = "sha256-K8W7qhh9RMth1gjncyRD4Yg2n/ZhWJxB7Y3lWjKWYa4=";
    };

    dontUnpack = true;
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      install -Dm755 "$src" "$out/bin/computer-use-linux"
      install -Dm755 "$indicator" "$out/bin/computer-use-linux-indicator"
      runHook postInstall
    '';

    meta = {
      description = "Native Linux desktop control for AI agents";
      homepage = "https://github.com/agent-sh/computer-use-linux";
      license = lib.licenses.mit;
      mainProgram = "computer-use-linux";
      platforms = [ "x86_64-linux" ];
    };
  };

  # wtype は仮想キーボード、glib は AT-SPI の gsettings/gdbus 用。
  # grim は niri 等 wlroots 系のスクリーンショット用（無いと gnome-shell 経由に落ちて niri で固まる）。
  computerUseLinuxWrapped = pkgs.writeShellScriptBin "computer-use-linux" ''
    export PATH="${
      lib.makeBinPath [
        pkgs.wtype
        pkgs.glib
        pkgs.dconf
        pkgs.grim
      ]
    }:$PATH"
    export GSETTINGS_SCHEMA_DIR="${pkgs.gsettings-desktop-schemas}/share/gsettings-schemas/${pkgs.gsettings-desktop-schemas.name}/glib-2.0/schemas"
    export COMPUTER_USE_LINUX_INDICATOR_BIN="${computerUseLinux}/bin/computer-use-linux-indicator"
    exec "${computerUseLinux}/bin/computer-use-linux" "$@"
  '';

  desktopServer = {
    command = "${computerUseLinuxWrapped}/bin/computer-use-linux";
    args = [ "mcp" ];
  };
in
{
  options.custom.users = myLib.mkUserOption {
    options.dev.mcp = lib.mkOption {
      type = lib.types.bool;
      default = false;
      internal = true;
      description = "Whether to configure shared MCP servers for this user";
    };
  };

  config = lib.mkIf (myLib.anyUser config (user: user.dev.mcp)) {
    home-manager.users = myLib.mkForEachUsers config (user: user.custom.dev.mcp) {
      home.packages = [ computerUseLinuxWrapped ];

      programs.mcp = {
        enable = true;
        servers.desktop = desktopServer;
      };

      programs.antigravity-cli.mcpServers.desktop = desktopServer;

      programs.opencode.settings.mcp.servers.desktop = {
        type = "local";
        command = [ desktopServer.command ] ++ desktopServer.args;
      };
    };
  };
}
