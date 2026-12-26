{...}: {
  imports = [
    ../drivers
    ./options.nix
    ./system.nix
    ./network.nix
    ./security.nix
    ./power.nix
    ./swap.nix
    ./login.nix
    ./hyprland.nix
    ./containers.nix
    ./fonts.nix
    ./desktop-services.nix
    ./shadowsocks.nix
    ./steam.nix
    ./home-manager.nix
  ];
}
