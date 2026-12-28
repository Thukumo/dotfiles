{
  lib,
  myLib,
  config,
  ...
}:
{
  options.custom.network.mycelium.enable = myLib.mkEnabledOption "mycelium";

  config = lib.mkIf config.custom.network.mycelium.enable {
    services.mycelium = {
      enable = true;
      openFirewall = true;
    };
    # systemd は StateDirectory の mode を StateDirectoryMode (既定 0755) に
    # 合わせるため、DynamicUser のまま 0700 を保つ。
    systemd.services.mycelium.serviceConfig = {
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    systemd.tmpfiles.rules = [
      "z /persist/var/lib/private/mycelium/key.bin 0600 - - -"
    ];
    # WARP's default ::/3 route covers 400::/7; keep Mycelium out of the tunnel.
    custom.network.cloudflare-warp.excludeRoutes = [ "400::/7" ];
    environment.persistence."/persist".directories = [
      {
        directory = "/var/lib/private/mycelium";
        mode = "0700";
      }
    ];
    environment.shellAliases =
      lib.warnIf (!(builtins.hasAttr config.networking.hostName config.custom.mycelium.hosts))
        "mycelium is enabled on '${config.networking.hostName}' but it is not registered in const/mycelium (custom.mycelium.hosts). Add its IPv6 address for cross-host name resolution."
        {
          my-addr = "sudo mycelium -k /var/lib/mycelium/key.bin inspect";
        };
  };
}
