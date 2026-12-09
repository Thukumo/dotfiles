{
  lib,
  config,
  pkgs,
  ...
}:

{
  options.custom.network.wifi = {
    enable = lib.mkEnableOption "wpa_supplicant Wi-Fi";
    fallbackToWPA2 = lib.mkEnableOption "gen config for WPA2";
  };

  config = lib.mkIf config.custom.network.wifi.enable {
    networking.wireless = {
      enable = true;
      inherit (config.custom.network.wifi) fallbackToWPA2;
      userControlled = true;
      secretsFile = config.age.secrets.wifi-pwds.path;
      extraConfigFiles = [
        config.age.secrets.eduroam.path
      ];
      networks = {
        "φ2".pskRaw = "ext:phi2_pwd";
        "X4S".pskRaw = "ext:X4S_pwd";
        "AP80211-5n".pskRaw = "ext:5n_pwd";
        "DigicreWiFi".pskRaw = "ext:DigicreWiFi_pwd";
      };
    };

    # wpa_supplicant は sleep/resume を ctrl_iface の RESUME でしか処理しない。
    # NixOS の素の構成では誰も送らないので、復帰時に無線IFへ通知する。
    # 応答しない場合に備えて 3 秒で打ち切り、失敗時はデーモンを restart する。
    powerManagement.resumeCommands = ''
      failed=0
      for i in /sys/class/net/*/wireless; do
        [ -e "$i" ] || continue
        iface=''${i#/sys/class/net/}; iface=''${iface%/wireless}
        ${pkgs.coreutils}/bin/timeout 3 ${pkgs.wpa_supplicant}/bin/wpa_cli -i "$iface" resume || failed=1
      done
      if [ "$failed" -ne 0 ]; then
        echo "wpa_cli resume failed; restarting wpa_supplicant" >&2
        ${pkgs.systemd}/bin/systemctl restart wpa_supplicant.service || true
      fi
    '';

    age.secrets."wifi-pwds" = {
      file = ./pwds.age;
      owner = "wpa_supplicant";
      group = "wpa_supplicant";
    };

    age.secrets.eduroam = {
      file = ./eduroam.age;
      owner = "wpa_supplicant";
      group = "wpa_supplicant";
    };
  };
}
