{
  desktopLib,
  ...
}:

{
  config = {
    home-manager.users = desktopLib.mkHome (user: user.custom.desktop.ime == "skk") (
      _:
      { pkgs, ... }:
      {
        # systemd.user.services."fcitx5-daemon".Service = {
        #   Restart = "always";
        # };
        xdg.configFile."autostart/org.fcitx.Fcitx5.desktop".text = ''
          [Desktop Entry]
          Type=Application
          Name=Fcitx 5
          Hidden=true
        '';
        # fcitx5-skk は dictionary_list に列挙した辞書しか読まない
        xdg.dataFile."fcitx5/skk/dictionary_list".text = ''
          type=file,file=$FCITX_CONFIG_DIR/skk/user.dict,mode=readwrite
          type=file,file=${pkgs.skkDictionaries.l}/share/skk/SKK-JISYO.L,mode=readonly
          type=file,file=${pkgs.skkDictionaries.jinmei}/share/skk/SKK-JISYO.jinmei,mode=readonly
          type=file,file=${pkgs.skkDictionaries.propernoun}/share/skk/SKK-JISYO.propernoun,mode=readonly
          type=file,file=${pkgs.skkDictionaries.emoji}/share/skk/SKK-JISYO.emoji,mode=readonly
        '';
        i18n.inputMethod = {
          enable = true;
          type = "fcitx5";
          fcitx5 = {
            waylandFrontend = true;
            addons = with pkgs; [
              fcitx5-gtk
              fcitx5-skk
              skkDictionaries.emoji
            ];
            settings = {
              inputMethod = {
                GroupOrder."0" = "Default";
                "Groups/0" = {
                  Name = "Default";
                  "Default Layout" = "jp";
                  "DefaultIM" = "skk";
                };
                "Groups/0/Items/0".Name = "skk";
              };
              addons = {
                skk = {
                  globalSection = {
                    # Rule = "azik";
                    Rule = "custom-no-kuten";
                    InitialInputMode = "Latin";
                    EggLikeNewLine = true;
                  };
                };
              };
            };
          };
        };
        xdg.configFile."libskk/rules/custom-no-kuten".source =
          let
            defaultRuleBase = "${pkgs.libskk}/share/libskk/rules/default";
            baseKeyMap = builtins.fromJSON (builtins.readFile "${defaultRuleBase}/keymap/default.json");
            fixedKeyMap = baseKeyMap // {
              define = baseKeyMap.define // {
                keymap = removeAttrs baseKeyMap.define.keymap [ "\\" ];
              };
            };
            customRuleName = "custom-no-kuten";
            meta = {
              name = customRuleName;
              description = "";
            };
          in
          pkgs.symlinkJoin {
            name = "libskk-rule-${customRuleName}";
            paths = [
              (pkgs.writeTextDir "keymap/default.json" (builtins.toJSON fixedKeyMap))
              (pkgs.writeTextDir "metadata.json" (builtins.toJSON meta))

              defaultRuleBase
            ];
          };
      }
    );
  };
}
