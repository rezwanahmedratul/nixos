{
  config,
  lib,
  ...
}: let
  fpEnabled = config.nixos.security.fingerprint.enable;
in {
  services.fprintd.enable = lib.mkDefault fpEnabled;

  security.pam.services = {
    # Password unlock stack for Desktop Shell WlSessionLock (always declared on all Hosts).
    rice-lock-password = {
      fprintAuth = false;
    };

    # Non-blocking fingerprint PAM stack run concurrently by WlSessionLock when enabled.
    rice-lock-fingerprint = lib.mkIf fpEnabled {
      unixAuth = false;
      fprintAuth = true;
    };

    # Keep display manager and TTY login password-only; login.nix sets sddm/sddm-greeter when login.enable = true.
    sddm.fprintAuth = lib.mkIf (!config.nixos.login.enable) false;
    sddm-greeter.fprintAuth = lib.mkIf (!config.nixos.login.enable) false;
    login.fprintAuth = false;

    sudo.fprintAuth = fpEnabled;
    polkit-1.fprintAuth = fpEnabled;
  };
}
