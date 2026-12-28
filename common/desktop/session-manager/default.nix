{
  lib,
  config,
  desktopLib,
  myLib,
  ...
}:
{
  options.custom.desktop = {
    sessionManager = lib.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "greetd"
          "tuigreet"
        ]
      );
      default = "tuigreet";
      description = "Session manager to use";
    };

    sessionCommand = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
      description = "Command to start the desktop session";
    };
  };

  imports = myLib.mkImportModules ./. [ ];

  config =
    lib.mkIf (config.custom.desktop.anyEnabled && config.custom.desktop.sessionManager != null)
      {
        security.pam.services.greetd.enableGnomeKeyring = true;
        home-manager.users = desktopLib.mkHome (_: true) (_user: {
          home.persistence."/persist".directories = [
            ".local/share/keyrings"
          ];
        });
      };
}
