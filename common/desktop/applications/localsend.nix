{
  lib,
  config,
  myLib,
  ...
}:
let
  anyUserEnabled = myLib.anyUser config (user: user.desktop.apps.localsend.enable);
in
{
  config = lib.mkIf anyUserEnabled {
    programs.localsend = {
      enable = true;
      # programs.localsend の openFirewall は既定で true
    };
  };
}
