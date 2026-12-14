{
  config,
  inputs,
  lib,
  ...
}: let
  locale = config.nixos.locale.defaultLocale;
in {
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
}
