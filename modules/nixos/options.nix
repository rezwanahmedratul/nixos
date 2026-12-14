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
