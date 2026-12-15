{
  config,
  lib,
  ...
}: let
  omniCfg = config.nixos.services.omniroute;
in {
  options.nixos.services.omniroute.enable = lib.mkEnableOption "OmniRoute OCI container under podman";

  config = {
    virtualisation = {
      docker.enable = false;

      podman = {
        enable = true;
        dockerCompat = true;
        dockerSocket.enable = true;
        defaultNetwork.settings.dns_enabled = true;
      };

      oci-containers = lib.mkMerge [
        {
          backend = "podman";
        }
        (lib.mkIf omniCfg.enable {
          containers.omniroute = {
            image = "diegosouzapw/omniroute:latest";
            autoStart = false;
            ports = [];
            volumes = [
              "/var/lib/omniroute:/app/data"
            ];
            environment = {
              PORT = "20128";
              HOSTNAME = "127.0.0.1";
              DATA_DIR = "/app/data";
            };
            extraOptions = [
              "--network=host"
              "--stop-timeout=40"
            ];
          };
        })
      ];
    };

    systemd.tmpfiles.rules = lib.mkIf omniCfg.enable [
      "d /var/lib/omniroute 0755 1000 1000 -"
    ];
  };
}
