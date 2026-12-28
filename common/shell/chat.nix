{
  lib,
  myConfig,
  ...
}:

lib.mkIf myConfig.shell.chat.enable {
  programs.antigravity-cli = {
    enable = true;
  };
  home.persistence."/persist".directories = [
    ".gemini"
  ];
}
