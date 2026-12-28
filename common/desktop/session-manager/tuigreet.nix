{
  lib,
  config,
  pkgs,
  ...
}:

{
  config =
    lib.mkIf (config.custom.desktop.anyEnabled && config.custom.desktop.sessionManager == "tuigreet")
      {
        services.greetd = {
          enable = true;
          useTextGreeter = true;
          settings = {
            default_session.command = "${pkgs.tuigreet}/bin/tuigreet --time --user-menu ${
              lib.optionalString (
                config.custom.desktop.sessionCommand != null
              ) "--cmd ${config.custom.desktop.sessionCommand}"
            }";
          };
        };
      };
}
