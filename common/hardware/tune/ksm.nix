{
  config,
  myLib,
  lib,
  pkgs,
  ...
}:
{
  options.custom.hardware.tune.ksm = {
    enable = myLib.mkEnabledOption "KSM (Kernel Samepage Merging)";
    enableForAll = lib.mkEnableOption "Enable ksm for all";
  };

  config = lib.mkIf config.custom.hardware.tune.ksm.enable {
    hardware.ksm.enable = true;
    # https://github.com/cachyos/cachyos-pkgbuilds/tree/master/cachyos-ksm-settings
    systemd.packages = lib.mkIf config.custom.hardware.tune.ksm.enableForAll [
      (pkgs.writeTextDir "lib/systemd/system/service.d/10-ksm.conf" ''
        [Service]
        MemoryKSM=yes
      '')
    ];
  };
}
