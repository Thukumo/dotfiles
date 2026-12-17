{
  lib,
  config,
  pkgs,
  myLib,
  ...
}:
let
  cfg = config.custom.users;
in
{
  options.custom.users = myLib.mkUserOption {
    options.dev.gns3 = {
      enable = lib.mkEnableOption "gns3";
    };
  };

  config = lib.mkIf (myLib.anyUser config (user: user.dev.gns3.enable)) {
    virtualisation.libvirtd.enable = true;

    # libvirtd が machined.service を socket より先に起動すると switch 時の socket 起動が
    # "Socket service ... already active, refusing" で失敗するため、socket を必須・先行にする
    systemd.services.systemd-machined = {
      requires = [ "systemd-machined.socket" ];
      after = [ "systemd-machined.socket" ];
    };

    programs.wireshark.enable = true;

    environment.systemPackages = with pkgs; [
      ubridge
    ];
    security.wrappers.ubridge = {
      source = "${pkgs.ubridge}/bin/ubridge";
      capabilities = "cap_net_admin,cap_net_raw+ep";
      owner = "root";
      group = "ubridge";
      permissions = "u+rx,g+x,o+x";
    };
    users.groups.ubridge = { };

    users.users = lib.mapAttrs (_: userConfig: {
      extraGroups = lib.optionals userConfig.dev.gns3.enable [
        "gns3"
        "ubridge"
        "libvirtd"
        "wireshark"
        "kvm"
      ];
    }) cfg;

    home-manager.users = myLib.mkForEachUsers config (user: user.custom.dev.gns3.enable) (_: {
      home.packages = with pkgs; [
        gns3-gui
        gns3-server
        xterm
        dynamips
        vpcs
        qemu_kvm
      ];
      home.persistence."/persist".directories = [
        "GNS3"
        ".config/GNS3"
      ];
    });
  };
}
