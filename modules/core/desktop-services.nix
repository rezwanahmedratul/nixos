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

  options.nixos.services = {
    nfs.enable = lib.mkEnableOption "NFS server and rpcbind";

    printing.enable = lib.mkEnableOption "CUPS printing, Avahi mDNS, and IPP-over-USB";

    syncthing.enable = lib.mkEnableOption "Syncthing continuous file synchronization";

    thunar.enable = lib.mkEnableOption "Thunar file manager and archive/volume plugins";

    flatpak = {
      enable = lib.mkEnableOption "Flatpak support via nix-flatpak";

      packages = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Declarative list of Flatpak application IDs to install.";
      };
    };

    virtManager.enable = lib.mkEnableOption "libvirtd and virt-manager for virtual machines";
  };

  config = lib.mkMerge [
    {
      # Installs the privileged gsr-kms-server wrapper required for Wayland KMS capture.
      programs.gpu-screen-recorder.enable = true;

      # Removable drive mounting (udisks2) and Nautilus virtual filesystems / volume monitors (gvfs).
      services.udisks2.enable = true;
      services.gvfs.enable = true;

      # mDNS/Zeroconf discovery for network shares (NAS) and local devices.
      services.avahi = {
        enable = true;
        nssmdns4 = true;
        openFirewall = true;
      };
    }

    (lib.mkIf cfg.nfs.enable {
      services = {
        rpcbind.enable = true;
        nfs.server.enable = true;
      };
    })

    (lib.mkIf cfg.printing.enable {
      services = {
        printing.enable = true;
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
        packages = cfg.flatpak.packages;
        update.onActivation = true;
      };
    })

    (lib.mkIf cfg.virtManager.enable {
      virtualisation.libvirtd.enable = true;
      programs.virt-manager.enable = true;
      users.users.${config.nixos.user}.extraGroups = ["libvirtd"];
    })

    (lib.mkIf config.nixos.apps.localsend.enable {
      programs.localsend.enable = true;
    })
  ];
}
