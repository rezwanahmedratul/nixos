{
  config,
  lib,
  ...
}: let
  locale = config.nixos.locale.defaultLocale;
in {
  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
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
