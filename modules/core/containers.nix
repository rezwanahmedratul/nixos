{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.services.docker;
in {
  options.nixos.services.docker.enable = lib.mkEnableOption "Docker container engine and docker-compose";

  config = {
    virtualisation = {
      docker.enable = lib.mkDefault cfg.enable;

      podman = {
        enable = false;
        dockerCompat = false;
        dockerSocket.enable = false;
      };

      oci-containers.backend = lib.mkIf cfg.enable "docker";
    };

    environment.systemPackages = lib.optionals cfg.enable [
      pkgs.docker-compose
    ];

    users.users.${config.nixos.user}.extraGroups = lib.mkIf cfg.enable (lib.mkAfter [
      "docker"
    ]);
  };
}
