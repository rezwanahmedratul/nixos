{
  config,
  lib,
  ...
}: {
  networking = {
    hostName = config.nixos.host;
    hostId = lib.mkIf (config.nixos.network.hostId != null) config.nixos.network.hostId;
    networkmanager.enable = lib.mkDefault config.nixos.network.networkmanager.enable;
  };

  systemd.services.NetworkManager-wait-online.enable = lib.mkDefault false;

  services.cloudflare-warp.enable = lib.mkIf config.nixos.services.cloudflareWarp.enable true;
}
