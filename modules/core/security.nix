{
  config,
  inputs,
  lib,
  ...
}: let
  fpEnabled = config.nixos.security.fingerprint.enable;
in {
  imports = [
    inputs.sops-nix.nixosModules.sops
  ];

  options.nixos.security = {
    fingerprint.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to enable fprintd and split fingerprint PAM unlock for this Host.";
    };
  };

  config = {
    sops.age.keyFile = lib.mkDefault "/var/lib/sops-nix/key.txt";

    services.fprintd.enable = lib.mkDefault fpEnabled;

    security.pam.services = {
      # Password unlock stack for Desktop Shell WlSessionLock (always declared on all Hosts).
      nixos-lock-password = {
        fprintAuth = false;
      };

      # Non-blocking fingerprint PAM stack run concurrently by WlSessionLock when enabled.
      nixos-lock-fingerprint = lib.mkIf fpEnabled {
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
  };
}
