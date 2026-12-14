{lib, ...}: {
  options.nixos = {
    host = lib.mkOption {
      type = lib.types.str;
      description = "Host name for this NixOS system.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      description = "Primary normal user account name for this Host.";
    };

    stateVersion = lib.mkOption {
      type = lib.types.str;
      default = "25.11";
      description = "NixOS system.stateVersion for this Host.";
    };

    home = {
      stateVersion = lib.mkOption {
        type = lib.types.str;
        default = "25.11";
        description = "Home Manager home.stateVersion for the primary user.";
      };
    };

    locale = {
      timeZone = lib.mkOption {
        type = lib.types.str;
        default = "Asia/Dhaka";
        description = "System time zone.";
      };

      defaultLocale = lib.mkOption {
        type = lib.types.str;
        default = "en_US.UTF-8";
        description = "Default system locale.";
      };

      keyMap = lib.mkOption {
        type = lib.types.str;
        default = "us";
        description = "Virtual console keyboard layout.";
      };
    };

    boot = {
      plymouth.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable Plymouth boot splash.";
      };

      systemdBoot.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable systemd-boot.";
      };

      efiCanTouchVariables = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether the bootloader may modify EFI NVRAM variables.";
      };
    };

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

    hardware = {
      profile = lib.mkOption {
        type = lib.types.enum [
          "intel"
          "amd"
          "nvidia"
          "nvidia-laptop"
          "amd-nvidia-hybrid"
          "vm"
        ];
        description = "Active GPU and platform hardware Profile.";
      };

      smartd.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable S.M.A.R.T. disk monitoring.";
      };

      intel = {
        enable = lib.mkEnableOption "Intel GPU drivers and VA-API/QuickSync media acceleration";
      };

      amd = {
        enable = lib.mkEnableOption "AMD GPU (amdgpu) drivers and VA-API acceleration";
        rocm.enable = lib.mkEnableOption "ROCm HIP runtime and /opt/rocm/hip tmpfiles symlink";
      };

      nvidia = {
        enable = lib.mkEnableOption "NVIDIA proprietary/open GPU drivers";

        open = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Whether to use the open-source NVIDIA kernel module.";
        };

        packageBranch = lib.mkOption {
          type = lib.types.enum [
            "stable"
            "production"
            "beta"
          ];
          default = "stable";
          description = "NVIDIA driver package branch in boot.kernelPackages.nvidiaPackages.";
        };

        powerManagement = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether to enable NVIDIA systemd power management.";
          };

          finegrained = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Whether to enable runtime D3 fine-grained power management (PRIME offload).";
          };
        };

        prime = {
          enable = lib.mkEnableOption "NVIDIA Optimus PRIME hybrid GPU support";

          mode = lib.mkOption {
            type = lib.types.enum [
              "offload"
              "sync"
              "reverseSync"
            ];
            default = "offload";
            description = "NVIDIA PRIME mode (offload, sync, or reverseSync).";
          };

          enableOffloadCmd = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Whether to provide the nvidia-offload helper command in offload/reverseSync modes.";
          };

          intelBusId = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "PCI bus ID of the Intel iGPU (e.g. PCI:0:2:0) for PRIME.";
          };

          amdgpuBusId = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "PCI bus ID of the AMD iGPU (e.g. PCI:5:0:0) for PRIME.";
          };

          nvidiaBusId = lib.mkOption {
            type = lib.types.nullOr lib.types.str;
            default = null;
            description = "PCI bus ID of the NVIDIA dGPU (e.g. PCI:1:0:0) for PRIME.";
          };
        };
      };

      gpu = {
        drmDevices = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [];
          description = "Ordered DRM device paths for Hyprland/Aquamarine AQ_DRM_DEVICES (colon-joined when non-empty).";
        };

        noHardwareCursors = lib.mkOption {
          type = lib.types.nullOr lib.types.int;
          default = null;
          description = "Optional Hyprland cursor.no_hardware_cursors override (0, 1, or 2).";
        };
      };

      vm = {
        guestServices.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to enable QEMU and SPICE guest services.";
        };

        softwareRender = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether to allow software rendering in VM environments.";
        };
      };
    };

    hyprland = {
      monitors = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [", preferred, auto, 1"];
        description = "Hyprland monitor definitions ('output, mode, position, scale').";
      };

      blur.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland window and layer blur.";
      };

      shadow.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland window drop shadows.";
      };

      animations.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland animations.";
      };

      touchpad.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland touchpad settings and gestures.";
      };
    };

    login = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable declarative SilentSDDM Wayland login manager.";
      };

      theme = lib.mkOption {
        type = lib.types.str;
        default = "catppuccin-mocha";
        description = "SilentSDDM theme name.";
      };

      scale = lib.mkOption {
        type = lib.types.number;
        default = 1.0;
        description = "Overall SilentSDDM UI scale multiplier.";
      };

      blur = lib.mkOption {
        type = lib.types.int;
        default = 15;
        description = "SilentSDDM login background blur radius (0 disables blur).";
      };

      brightness = lib.mkOption {
        type = lib.types.number;
        default = -0.15;
        description = "SilentSDDM login background brightness adjustment (-1.0 to 1.0).";
      };

      enableAnimations = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable SilentSDDM animations.";
      };

      profileIcons = lib.mkOption {
        type = lib.types.attrsOf (lib.types.either lib.types.path lib.types.str);
        default = {};
        description = "Mapping of user names to Declarative Layer avatar image paths.";
      };
    };

    theme = {
      wallpaper = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        default = "${../../assets/wallpapers}/tree.png";
        description = "Initial Declarative Layer seed wallpaper path for the Runtime Layer.";
      };

      mode = lib.mkOption {
        type = lib.types.enum [
          "dark"
          "light"
        ];
        default = "dark";
        description = "Initial color polarity mode seeded into the Runtime Layer.";
      };

      scheme = lib.mkOption {
        type = lib.types.enum [
          "tonal-spot"
          "vibrant"
          "expressive"
          "fidelity"
          "content"
          "neutral"
          "monochrome"
          "rainbow"
          "fruit-salad"
        ];
        default = "tonal-spot";
        description = "Initial matugen scheme type seeded into the Runtime Layer.";
      };

      wallpaperDir = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        default = ../../assets/wallpapers;
        description = "Directory of wallpapers available to the Desktop Shell wallpaper picker.";
      };

      sddmWallpaper = lib.mkOption {
        type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
        default = null;
        description = "Optional Declarative Layer SilentSDDM background override; defaults to nixos.theme.wallpaper when null.";
      };
    };

    security = {
      fingerprint.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable fprintd and split fingerprint PAM unlock for this Host.";
      };
    };

    idle = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable hypridle idle timeouts (dim, lock, DPMS off, suspend) for this Host.";
      };

      dimTimeout = lib.mkOption {
        type = lib.types.int;
        default = 150;
        description = "Idle timeout in seconds before dimming the display backlight.";
      };

      lockTimeout = lib.mkOption {
        type = lib.types.int;
        default = 300;
        description = "Idle timeout in seconds before locking the Desktop Shell session.";
      };

      dpmsTimeout = lib.mkOption {
        type = lib.types.int;
        default = 330;
        description = "Idle timeout in seconds before turning displays off via DPMS.";
      };

      suspendTimeout = lib.mkOption {
        type = lib.types.int;
        default = 900;
        description = "Idle timeout in seconds before suspending the Host.";
      };
    };

    power = {
      backend = lib.mkOption {
        type = lib.types.enum [
          "ppd"
          "tlp"
          "auto-cpufreq"
          "none"
        ];
        default = "none";
        description = "Power management backend service for this Host (ppd, tlp, auto-cpufreq, or none).";
      };
    };

    services = {
      omniroute.enable = lib.mkEnableOption "OmniRoute OCI container under podman";

      cloudflareWarp.enable = lib.mkEnableOption "Cloudflare WARP client service";

      shadowsocks = {
        enable = lib.mkEnableOption "Shadowsocks client via sops-nix";

        sopsFile = lib.mkOption {
          type = lib.types.nullOr lib.types.path;
          default = null;
          description = "Optional path to a sops-encrypted Shadowsocks JSON/YAML secret file; falls back to sops.defaultSopsFile when null.";
        };
      };

      nfs.enable = lib.mkEnableOption "NFS server and rpcbind";

      printing.enable = lib.mkEnableOption "CUPS printing, Avahi mDNS, and IPP-over-USB";

      syncthing.enable = lib.mkEnableOption "Syncthing continuous file synchronization";

      thunar.enable = lib.mkEnableOption "Thunar file manager and archive/volume plugins";

      flatpak.enable = lib.mkEnableOption "Flatpak support via nix-flatpak";

      steam.enable = lib.mkEnableOption "Steam with gamescope, gamemode, mangohud, and Hyprland GPU flag stripping";
    };

    apps = {
      libreoffice.enable = lib.mkEnableOption "LibreOffice office suite";

      telegram.enable = lib.mkEnableOption "Telegram Desktop";

      localsend.enable = lib.mkEnableOption "LocalSend local network file sharing";

      obsStudio.enable = lib.mkEnableOption "OBS Studio";

      vscode.enable = lib.mkEnableOption "Visual Studio Code (keeps own editor theme)";

      antigravity.enable = lib.mkEnableOption "Google Antigravity IDE via antigravity-nix (keeps own editor theme)";

      ai = {
        claudeCode.enable = lib.mkEnableOption "Claude Code CLI via llm-agents";

        openCode.enable = lib.mkEnableOption "OpenCode CLI via llm-agents";

        geminiCli.enable = lib.mkEnableOption "Gemini CLI via llm-agents";
      };
    };

    terminal = {
      default = lib.mkOption {
        type = lib.types.enum [
          "alacritty"
          "kitty"
          "ghostty"
        ];
        default = "alacritty";
        description = "Default terminal emulator for this Host.";
      };

      alacritty.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable the Alacritty terminal emulator.";
      };

      kitty.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable the Kitty terminal emulator.";
      };

      ghostty.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable the Ghostty terminal emulator.";
      };
    };
  };
}
