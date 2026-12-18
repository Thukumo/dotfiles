{ pkgs, ... }:

{
  programs.nixvim = {
    # カスタムプラグイン(NixVimモジュール化されていないもの)
    extraPlugins = [
      {
        plugin = pkgs.vimUtils.buildVimPlugin {
          name = "accelerated-jk.nvim";
          src = pkgs.fetchFromGitHub {
            owner = "rainbowhxch";
            repo = "accelerated-jk.nvim";
            rev = "8fb5dad4ccc1811766cebf16b544038aeeb7806f";
            hash = "sha256-zpjqCARlQU6g50s8wpaqN9xFK4tdUbrxU6MJrQZfSA8=";
          };
        };
      }
    ];
    extraConfigLua = ''
      ${builtins.readFile ./luaconfig/accelerated-jk.luaconfig}
    '';
  };
}
