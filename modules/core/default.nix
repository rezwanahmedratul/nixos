{...}: {
  imports = [
    ../drivers
    ./options.nix
    ./system.nix
    ./network.nix
    ./security.nix
    ./power.nix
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
