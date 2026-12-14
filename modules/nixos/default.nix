{...}: {
  imports = [
    ./options.nix
    ./core.nix
    ./apps.nix
    ./boot.nix
    ./containers.nix
    ./hardware.nix
    ./network.nix
    ./power.nix
    ./services.nix
    ./shadowsocks.nix
    ./sops.nix
    ./steam.nix
    ./users.nix
    ./home-manager.nix
  ];
}
