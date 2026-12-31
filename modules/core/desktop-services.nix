{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.services;

  gvfsUnmountFuse = pkgs.writeShellApplication {
    name = "nixos-gvfs-unmount-fuse";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.fuse3
      pkgs.systemd
    ];
    text = ''
      # Lazy-unmount gvfsd-fuse filesystems before suspend/hibernate to prevent
      # the kernel freeze from timing out on uninterruptible FUSE I/O, then
      # schedule a delayed user-level gvfs-daemon restart after wake.
      action="''${1:-}"

      if [[ "$action" == "pre" ]]; then
        while IFS=' ' read -r _ mountpoint fstype _; do
          if [[ "$fstype" == "fuse.gvfsd-fuse" ]]; then
            mountpoint=$(printf '%b' "$mountpoint")
            fusermount3 -uz "$mountpoint" 2>/dev/null || true
          fi
        done </proc/mounts
      elif [[ "$action" == "post" ]]; then
        for uid_dir in /run/user/*; do
          [[ -d "$uid_dir" ]] || continue
          uid=$(basename "$uid_dir")
          [[ "$uid" =~ ^[0-9]+$ ]] || continue
          # Skip non-graphical system UIDs (e.g. sddm greeter).
          (( uid >= 1000 )) || continue
          if [[ -S "$uid_dir/bus" ]]; then
            systemd-run --quiet --no-block --collect --on-active=5 --timer-property=AccuracySec=1s \
              --uid="$uid" \
              --setenv=DBUS_SESSION_BUS_ADDRESS="unix:path=$uid_dir/bus" \
              --setenv=XDG_RUNTIME_DIR="$uid_dir" \
              systemctl --user restart gvfs-daemon.service 2>/dev/null || true
          fi
        done
      fi
    '';
  };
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

    avahi.enable = lib.mkEnableOption "Avahi mDNS/Zeroconf discovery (also enabled automatically with printing)";

    udisks2.enable = lib.mkEnableOption "udisks2 removable drive mounting daemon";

    gvfs.enable = lib.mkEnableOption "gvfs virtual filesystems and volume monitors";

    gvfsSleepFix.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Lazy-unmount gvfsd-fuse pre-sleep and schedule a delayed gvfs-daemon restart post-wake (active when gvfs is enabled).";
    };

    crashWatch.enable = lib.mkEnableOption "lightweight user service watching coredumpctl/journald for crashes and notifying the user";
  };

  config = lib.mkMerge [
    {
      # Installs the privileged gsr-kms-server wrapper required for Wayland KMS capture.
      programs.gpu-screen-recorder.enable = true;

      # Opt-in daemons for removable drive mounting (udisks2) and Nautilus virtual
      # filesystems / volume monitors (gvfs). Keep Secret Service keyring for desktop apps.
      services.udisks2.enable = lib.mkDefault cfg.udisks2.enable;
      services.gvfs.enable = lib.mkDefault cfg.gvfs.enable;
      services.gnome.gnome-keyring.enable = true;

      environment.etc."systemd/system-sleep/nixos-gvfs-unmount-fuse" = lib.mkIf (cfg.gvfs.enable && cfg.gvfsSleepFix.enable) {
        source = "${gvfsUnmountFuse}/bin/nixos-gvfs-unmount-fuse";
        mode = "0755";
      };

      # mDNS/Zeroconf discovery for network shares (NAS) and local devices (also required by printing).
      services.avahi = lib.mkIf (cfg.avahi.enable || cfg.printing.enable) {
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
        update.onActivation = false;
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
