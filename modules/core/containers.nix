{
  config,
  lib,
  pkgs,
  ...
}: {
  virtualisation = {
    docker.enable = true;

    podman = {
      enable = false;
      dockerCompat = false;
      dockerSocket.enable = false;
    };

    oci-containers.backend = "docker";
  };

  environment.systemPackages = [
    pkgs.docker-compose
  ];

  users.users.${config.nixos.user}.extraGroups = lib.mkAfter [
    "docker"
  ];
}
