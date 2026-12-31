{
  lib,
  myLib,
  config,
  pkgs,
  ...
}:

{
  options.custom.users = myLib.mkUserOption (
    { config, ... }:
    {
      options.dev.agy = {
        enable = myLib.mkEnabledOption "agy (Antigravity CLI)";
      };
      config.dev.mcp = lib.mkIf config.dev.agy.enable true;
    }
  );

  config = lib.mkIf (myLib.anyUser config (user: user.dev.agy.enable)) {
    nixpkgs.config.allowUnfreePackages = [ pkgs.antigravity-cli.pname ];

    home-manager.users = myLib.mkForEachUsers config (user: user.custom.dev.agy.enable) {
      programs.antigravity-cli = {
        enable = true;
        # agy が trustedWorkspaces 等を settings.json に書き戻すため、宣言したキーだけをマージする
        mutableSettings = true;
        settings = {
          allowNonWorkspaceAccess = true;
          model = "Orchestrator (Neon)";
          orchestrator = {
            planner = "Gemini Neon (XHigh)";
            executor = "Gemini Helium (XHigh)";
          };
          showThinking = true;
          # OpenCode の既定 allow 寄りに合わせる（ask/deny ルールは有効のまま）
          toolPermission = "always-proceed";
          usageIndicators = [
            "context"
            "quota"
            "reset"
          ];
          verbosity = "high";
        };
      };
      home.persistence."/persist".directories = [
        ".gemini"
      ];
    };
  };
}
