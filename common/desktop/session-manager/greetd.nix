{
  lib,
  config,
  ...
}:

{
  config =
    lib.mkIf (config.custom.desktop.anyEnabled && config.custom.desktop.sessionManager == "greetd")
      {
        services.greetd = {
          enable = true;
          settings = {
            default_session.user = config.custom.defaultUser;
            default_session.command = config.custom.desktop.sessionCommand;
            initial_session.user = config.custom.defaultUser;
            initial_session.command = config.custom.desktop.sessionCommand;
          };
        };
      };
}
