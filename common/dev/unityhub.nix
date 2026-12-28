{
  lib,
  config,
  myLib,
  pkgs,
  ...
}:

let
  # Unity の配布サーバは HTTP/2 で途中停止しやすいので HTTP/1.1 に固定する
  unityhub = pkgs.unityhub.overrideAttrs (old: {
    src = old.src.overrideAttrs (_: {
      curlOptsList = [ "--http1.1" ];
    });
  });
in
{
  options.custom.users = myLib.mkUserOption {
    options.dev.unityhub.enable = lib.mkEnableOption "Unity Hub";
  };

  config = lib.mkIf (myLib.anyUser config (user: user.dev.unityhub.enable)) {
    nixpkgs.config.allowUnfreePackages = [
      pkgs.unityhub.pname
      pkgs.corefonts.pname
    ];
    home-manager.users = myLib.mkForEachUsers config (user: user.custom.dev.unityhub.enable) (
      _:
      { pkgs, ... }:
      {
        home.packages = with pkgs; [
          unityhub
        ];
        home.persistence."/persist" = {
          directories = [
            "Unity"
            ".config/unity3d"
            ".config/unityhub"
            ".local/share/unity3d"
          ];
        };
      }
    );
  };
}
