{
  inputs,
  config,
  ...
}:

{
  home-manager.users."${config.custom.defaultUser}" = {
    home.persistence."/persist".directories = [ "Documents/blog" ];

    services.podman.containers = {
      blog = {
        image = "docker-archive:${inputs.blog.packages.x86_64-linux.image}";
        network = "host";
        volumes = [ "/persist/home/${config.custom.defaultUser}/Documents/blog:/data" ];
        environment.LEPTOS_SITE_ADDR = "127.0.0.1:8184";
      };
    };
  };
}
