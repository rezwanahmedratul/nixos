{
  config,
  lib,
  ...
}: {
  options.nixos = {
    network = {
      hostId = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional 8-hex-character networking.hostId.";
      };

      networkmanager.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable NetworkManager.";
      };
    };

    services = {
      cloudflareWarp.enable = lib.mkEnableOption "Cloudflare WARP client service";
      openssh.enable = lib.mkEnableOption "OpenSSH server with firewall port open";
    };
  };

  config = {
    networking = {
      hostName = config.nixos.host;
      hostId = lib.mkIf (config.nixos.network.hostId != null) config.nixos.network.hostId;
      networkmanager.enable = lib.mkDefault config.nixos.network.networkmanager.enable;
    };

    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
      settings.General = {
        Experimental = true;
      };
    };

    systemd.services.NetworkManager-wait-online.enable = lib.mkDefault false;

    services.cloudflare-warp.enable = lib.mkIf config.nixos.services.cloudflareWarp.enable true;

    services.openssh = lib.mkIf config.nixos.services.openssh.enable {
      enable = true;
      openFirewall = true;
    };
  };
}
