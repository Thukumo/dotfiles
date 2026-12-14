{
  inputs,
  config,
  ...
}:

{
  home-manager.users."${config.custom.defaultUser}" = {
    age.secrets.nowplaying_token.file = ../../../common/desktop/services/nowplaying/nowplaying-token.age;

    home.persistence."/persist".directories = [ ".local/share/nowplaying" ];

    services.podman.containers = {
      nowplaying = {
        image = "docker-archive:${inputs.nowplaying.packages.x86_64-linux.image}";
        network = "host";
        environment = {
          NOWPLAYING_BIND = "127.0.0.1:8181";
          NOWPLAYING_DATA = "/data/listens.jsonl";
        };
        volumes = [ "/persist/home/${config.custom.defaultUser}/.local/share/nowplaying:/data" ];
        # agenix default secret location, %t expands to $XDG_RUNTIME_DIR
        environmentFile = [ "%t/agenix/nowplaying_token" ];
      };

      dashboard = {
        image = "docker-archive:${inputs.nowplaying.packages.x86_64-linux.image-dashboard}";
        network = "host";
        environment = {
          NOWPLAYING_DASHBOARD_BIND = "127.0.0.1:8183";
          NOWPLAYING_API = "http://127.0.0.1:8181";
        };
      };
    };
  };
}
