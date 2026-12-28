_:

{
  programs.nixvim.plugins = {
    # cmdline補完
    cmp-cmdline.enable = true;

    luasnip.enable = true;

    # Treesitter
    treesitter = {
      enable = true;
      highlight.enable = true;
      indent.enable = true;
      settings.auto_install = false;
    };

    # インクリメント・デクリメント
    dial = {
      enable = true;
      luaConfig.post = builtins.readFile ../luaconfig/dial.luaconfig;
    };
  };
}
