{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  locale = config.nixos.locale.defaultLocale;
in {
  options.nixos = {
    locale = {
      timeZone = lib.mkOption {
        type = lib.types.str;
        default = "UTC";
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
  };

  config = {
    nixpkgs = {
      config.allowUnfree = lib.mkDefault true;
      overlays = [
        inputs.antigravity-nix.overlays.default
        inputs.llm-agents.overlays.shared-nixpkgs
      ];
    };

    nix.settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
      auto-optimise-store = true;
      extra-substituters = [
        "https://cache.numtide.com"
        "https://hyprland.cachix.org"
        "https://nix-community.cachix.org"
      ];
      extra-trusted-public-keys = [
        "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
        "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
        "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      ];
      allowed-users = [config.nixos.user];
    };

    boot = {
      kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
      loader = {
        systemd-boot.enable = lib.mkDefault config.nixos.boot.systemdBoot.enable;
        efi.canTouchEfiVariables = lib.mkDefault config.nixos.boot.efiCanTouchVariables;
      };
      plymouth.enable = lib.mkDefault config.nixos.boot.plymouth.enable;
    };

    users = {
      mutableUsers = lib.mkDefault true;
      users.${config.nixos.user} = {
        isNormalUser = true;
        shell = pkgs.zsh;
        extraGroups = [
          "wheel"
          "networkmanager"
          "video"
          "input"
        ];
      };
    };

    programs = {
      dconf.enable = lib.mkDefault true;
      zsh.enable = lib.mkDefault true;
      kdeconnect.enable = lib.mkDefault true;
    };

    time.timeZone = config.nixos.locale.timeZone;

    i18n = {
      defaultLocale = locale;
      extraLocaleSettings = {
        LC_ADDRESS = locale;
        LC_IDENTIFICATION = locale;
        LC_MEASUREMENT = locale;
        LC_MONETARY = locale;
        LC_NAME = locale;
        LC_NUMERIC = locale;
        LC_PAPER = locale;
        LC_TELEPHONE = locale;
        LC_TIME = locale;
      };
    };

    console.keyMap = config.nixos.locale.keyMap;

    system.stateVersion = config.nixos.stateVersion;
  };
}
