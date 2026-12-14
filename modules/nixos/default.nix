{...}: {
  imports = [
    ./options.nix
    ./core.nix
    ./boot.nix
    ./hardware.nix
    ./network.nix
    ./users.nix
    ./home-manager.nix
  ];
}
