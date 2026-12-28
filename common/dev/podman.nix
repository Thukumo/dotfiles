{
  lib,
  config,
  myLib,
  ...
}:

{
  options.custom.users = myLib.mkUserOption {
    options.dev.podman = {
      enable = lib.mkEnableOption "podman";
    };
  };

  config =
    lib.mkIf (myLib.anyUser config (user: user.dev.podman.enable || user.desktop.winapps != null))
      {
        virtualisation = {
          containers.enable = true;
          podman = {
            enable = true;
            dockerCompat = true;
            dockerSocket.enable = true;
            defaultNetwork.settings.dns_enabled = true;
            autoPrune.enable = true;
          };
        };

        # switch-to-configuration のユーザーユニット移行処理から触られないようにする
        systemd.user.services.podman-auto-update = {
          overrideStrategy = "asDropinIfExists";
          unitConfig.X-OnlyManualStart = true;
          # NixOS側のデフォルトPATHがhome-manager側の/run/wrappers/bin入りPATHを上書きし、
          # rootless podmanがnewuidmapを見つけられなくなるのを防ぐ
          enableDefaultPath = false;
        };

        home-manager.users =
          myLib.mkForEachUsers config
            (user: user.custom.dev.podman.enable || user.custom.desktop.winapps != null)
            (
              _user:
              { pkgs, ... }:
              {
                home.packages = with pkgs; [
                  podman-compose
                ];
                home.shellAliases = {
                  docker = "podman";
                };
                # なんかvirtualisation.podmanに依存しているっぽいので、virtualisation〜も要る
                services.podman = {
                  enable = true;
                  enableTypeChecks = true;
                  autoUpdate.onCalendar = "daily";
                };
                # rootlessのautoPrune
                systemd.user.services.podman-auto-update.Service.ExecStartPost =
                  lib.mkForce "${pkgs.podman}/bin/podman image prune -a -f";
                # pullが5分を超えるので1時間まで許容
                systemd.user.services.podman-auto-update.Service.TimeoutStartSec = lib.mkForce "1h";
                home.persistence."/persist".directories = [
                  ".local/share/containers"
                ];
              }
            );
      };
}
