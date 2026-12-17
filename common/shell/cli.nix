{ pkgs, ... }:

{
  home.packages = with pkgs; [
    fastfetch
    gotop
    bluetui
    wev

    gdu

    _7zz

    wiremix

    wl-clipboard-rs

    cargo
    rustc
    clippy
    rustfmt

    hyperfine
  ];

  programs.zellij = {
    enable = true;
    settings = {
      show_startup_tips = false;
      on_quit = "ask_detach";
    };
  };
}
