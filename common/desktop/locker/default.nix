{
  lib,
  config,
  desktopLib,
  myLib,
  ...
}:
let
  hasLocker = name: myLib.anyUser config (user: user.desktop.locker == name);
in
{
  options.custom.users = myLib.mkUserOption {
    options.desktop.locker = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "hyprlock"
          "swaylock"
        ]
      );
      default = "swaylock";
      description = "Screen locker to use";
    };
  };

  imports = myLib.mkImportModules ./. [ ];

  config = lib.mkIf (hasLocker "hyprlock" || hasLocker "swaylock") {
    security.pam.services = {
      hyprlock = lib.mkIf (hasLocker "hyprlock") { };
      swaylock = lib.mkIf (hasLocker "swaylock") { };
    };

    home-manager.users = desktopLib.mkHome (_: true) (user: {
      programs.hyprlock = lib.mkIf (user.custom.desktop.locker == "hyprlock") {
        enable = true;
        settings = {
          general = {
            no_fade_in = false;
            grace = 0;
            disable_loading_bar = true;
          };

          background = lib.mkForce [
            {
              path = "screenshot";
              blur_passes = 3;
              blur_size = 8;
              noise = 0.0117;
            }
          ];
        };
      };
      programs.swaylock.enable = user.custom.desktop.locker == "swaylock";
    });
  };
}
