{
  config,
  pkgs,
  desktopLib,
  ...
}:

{
  home-manager.users = desktopLib.mkHome (user: user.custom.desktop.locker != null) (
    user: _: {
      home.shellAliases = {
        insomnia = "sh -c 'touch \"$XDG_RUNTIME_DIR/no-suspend\"'";
        sleepy = "sh -c 'rm -f \"$XDG_RUNTIME_DIR/no-suspend\"'";
        awake = "sh -c 'touch \"$XDG_RUNTIME_DIR/no-lock\"'";
        asleep = "sh -c 'rm -f \"$XDG_RUNTIME_DIR/no-lock\"'";
      };

      services.hypridle = {
        enable = true;
        settings = {
          general = {
            lock_cmd =
              let
                locker = user.custom.desktop.locker;
              in
              "${pkgs.procps}/bin/pkill -x ${locker} 2>/dev/null; ${pkgs.${locker}}/bin/${locker}";
            before_sleep_cmd = "loginctl lock-session";
          };

          listener = [
            {
              timeout = 300; # 5min
              on-timeout = "[ ! -f \"$XDG_RUNTIME_DIR/no-lock\" ] && loginctl lock-session";
            }
            {
              timeout = 330; # 5.5min
              on-timeout = "[ ! -f \"$XDG_RUNTIME_DIR/no-lock\" ] && niri msg action power-off-monitors";
            }
            {
              timeout = 600; # 10min
              on-timeout = "[ ! -f \"$XDG_RUNTIME_DIR/no-suspend\" ] && [ ! -f \"$XDG_RUNTIME_DIR/no-lock\" ] && systemctl ${config.custom.power.sleepAction}";
            }
          ];
        };
      };
    }
  );
}
