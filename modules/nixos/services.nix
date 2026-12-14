{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.services;
in {
  imports = [
    inputs.nix-flatpak.nixosModules.nix-flatpak
  ];

  config = lib.mkMerge [
    (lib.mkIf cfg.nfs.enable {
      services = {
        rpcbind.enable = true;
        nfs.server.enable = true;
      };
    })

    (lib.mkIf cfg.printing.enable {
      services = {
        printing.enable = true;
        avahi = {
          enable = true;
          nssmdns4 = true;
          openFirewall = true;
        };
        ipp-usb.enable = true;
      };
    })

    (lib.mkIf cfg.syncthing.enable {
      services.syncthing = {
        enable = true;
        user = config.nixos.user;
        dataDir = "/home/${config.nixos.user}";
        configDir = "/home/${config.nixos.user}/.config/syncthing";
      };
    })

    (lib.mkIf cfg.thunar.enable {
      programs.thunar = {
        enable = true;
        plugins = [
          pkgs.thunar-archive-plugin
          pkgs.thunar-volman
        ];
      };
      environment.systemPackages = [
        pkgs.ffmpegthumbnailer
      ];
    })

    # Do not configure xdg.portal here; Hyprland owns xdg-desktop-portal-hyprland.
    (lib.mkIf cfg.flatpak.enable {
      services.flatpak = {
        enable = true;
        update.onActivation = true;
      };
    })
  ];
}
