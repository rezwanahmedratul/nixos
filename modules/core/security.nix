{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  fpEnabled = config.nixos.security.fingerprint.enable;
  fprintTuiEnabled = fpEnabled && config.nixos.security.fprintTui.enable;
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
    fprintTui.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to install fprint-tui for managing fprintd fingerprint slots (requires fingerprint.enable).";
    };
  };

  config = {
    sops.age.keyFile = lib.mkDefault "/var/lib/sops-nix/key.txt";

    services.fprintd.enable = lib.mkDefault fpEnabled;

    environment.systemPackages = lib.optionals fprintTuiEnabled [
      inputs.fprint-tui.packages.${pkgs.stdenv.hostPlatform.system}.default
    ];

    # Reset wedged USB fingerprint readers (e.g., Synaptics 06cb:00f0) after s2idle suspend.
    powerManagement.resumeCommands = lib.mkIf fpEnabled (lib.mkAfter ''
      ${pkgs.systemd}/bin/systemctl try-restart fprintd.service || true
    '');

    security.pam.services = {
      # Password unlock stack for qylock-lock (always declared on all Hosts).
      nixos-lock-password = {
        fprintAuth = false;
      };

      # Non-blocking fingerprint PAM stack run concurrently by qylock-lock when enabled.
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
