{
  config,
  inputs,
  lib,
  options,
  pkgs,
  ...
}: let
  fpEnabled = config.nixos.security.fingerprint.enable;
  fprintTuiEnabled = fpEnabled && config.nixos.security.fprintTui.enable;
  faceEnabled = config.nixos.security.faceAuth.enable;
  faceSudoPolkitEnabled = faceEnabled && config.nixos.security.faceAuth.sudoPolkit.enable;
  faceDevicePath = config.nixos.security.faceAuth.devicePath;
  ghTokenCfg = config.nixos.security.githubAccessToken;
  ghTokenHasSecretSource = ghTokenCfg.sopsFile != null || options.sops.defaultSopsFile.isDefined;
  whKeyCfg = config.nixos.security.wallhavenApiKey;
  whKeyHasSecretSource = whKeyCfg.sopsFile != null || options.sops.defaultSopsFile.isDefined;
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
    faceAuth = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable Howdy IR facial authentication and split face PAM unlock for this Host.";
      };
      devicePath = lib.mkOption {
        type = lib.types.str;
        default = "/dev/video2";
        description = "V4L2 device path (prefer a stable /dev/v4l/by-path/... symlink) for the IR camera.";
      };
      sudoPolkit.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Howdy face authentication on sudo and polkit-1 (requires faceAuth.enable).";
      };
    };
    githubAccessToken = {
      enable = lib.mkEnableOption "GitHub access-token for Nix via sops-nix template (raises API rate limit from 60 to 5,000 req/hr)";
      sopsFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional path to a sops-encrypted YAML/JSON secret file; falls back to sops.defaultSopsFile when null.";
      };
      key = lib.mkOption {
        type = lib.types.str;
        default = "github_access_token";
        description = "Key name inside the sops secret file holding the fine-grained GitHub PAT.";
      };
    };
    wallhavenApiKey = {
      enable = lib.mkEnableOption "Wallhaven API key via sops-nix (required for NSFW purity and personal browsing filters)";
      sopsFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional path to a sops-encrypted YAML/JSON secret file; falls back to sops.defaultSopsFile when null.";
      };
      key = lib.mkOption {
        type = lib.types.str;
        default = "wallhaven_api_key";
        description = "Key name inside the sops secret file holding the Wallhaven API key.";
      };
    };
  };

  config = {
    assertions = [
      {
        assertion = !ghTokenCfg.enable || ghTokenHasSecretSource;
        message = "nixos.security.githubAccessToken.enable requires nixos.security.githubAccessToken.sopsFile or sops.defaultSopsFile to be set.";
      }
      {
        assertion = !whKeyCfg.enable || whKeyHasSecretSource;
        message = "nixos.security.wallhavenApiKey.enable requires nixos.security.wallhavenApiKey.sopsFile or sops.defaultSopsFile to be set.";
      }
    ];

    sops = {
      age.keyFile = lib.mkDefault "/var/lib/sops-nix/key.txt";

      secrets."github-access-token" = lib.mkIf (ghTokenCfg.enable && ghTokenHasSecretSource) (
        {
          key = ghTokenCfg.key;
        }
        // lib.optionalAttrs (ghTokenCfg.sopsFile != null) {
          sopsFile = ghTokenCfg.sopsFile;
        }
      );

      secrets."wallhaven-api-key" = lib.mkIf (whKeyCfg.enable && whKeyHasSecretSource) (
        {
          key = whKeyCfg.key;
          owner = config.nixos.user;
          mode = "0400";
        }
        // lib.optionalAttrs (whKeyCfg.sopsFile != null) {
          sopsFile = whKeyCfg.sopsFile;
        }
      );

      templates."nix-access-tokens" = lib.mkIf (ghTokenCfg.enable && ghTokenHasSecretSource) {
        content = ''
          access-tokens = github.com=${config.sops.placeholder."github-access-token"}
        '';
        owner = "root";
        group = config.users.users.${config.nixos.user}.group;
        mode = "0440";
      };
    };

    nix.extraOptions = lib.mkIf (ghTokenCfg.enable && ghTokenHasSecretSource) (lib.mkAfter ''
      !include ${config.sops.templates."nix-access-tokens".path}
    '');

    services.fprintd.enable = lib.mkDefault fpEnabled;

    services.howdy = lib.mkIf faceEnabled {
      enable = true;
      # Convenience alternative rather than mandatory 2FA; password and fingerprint remain fallbacks.
      control = "sufficient";
      settings = {
        core = {
          abort_if_lid_closed = true;
          abort_if_ssh = true;
        };
        video = {
          device_path = faceDevicePath;
          timeout = 3;
        };
      };
    };

    environment.systemPackages =
      [
        pkgs.age
        pkgs.sops
      ]
      ++ lib.optionals fprintTuiEnabled [
        inputs.fprint-tui.packages.${pkgs.stdenv.hostPlatform.system}.default
      ];

    # Reset wedged USB fingerprint readers (e.g., Synaptics 06cb:00f0) after s2idle suspend.
    powerManagement.resumeCommands = lib.mkIf fpEnabled (lib.mkAfter ''
      ${pkgs.systemd}/bin/systemctl try-restart fprintd.service || true
    '');

    # Disable Howdy globally by default so only explicitly opted-in PAM stacks invoke the IR camera.
    security.pam.howdy.enable = lib.mkIf faceEnabled false;

    security.pam.services = {
      # Password unlock stack for qylock-lock (always declared on all Hosts).
      nixos-lock-password = {
        fprintAuth = false;
        howdy.enable = false;
      };

      # Non-blocking fingerprint PAM stack run concurrently by qylock-lock when enabled.
      nixos-lock-fingerprint = lib.mkIf fpEnabled {
        unixAuth = false;
        fprintAuth = true;
        howdy.enable = false;
      };

      # Non-blocking face PAM stack run concurrently by qylock-lock when enabled.
      nixos-lock-face = lib.mkIf faceEnabled {
        unixAuth = false;
        fprintAuth = false;
        howdy.enable = true;
      };

      # Keep display manager and TTY login password-only; login.nix sets sddm/sddm-greeter when login.enable = true.
      sddm = {
        fprintAuth = lib.mkIf (!config.nixos.login.enable) false;
        howdy.enable = lib.mkIf (!config.nixos.login.enable) false;
      };
      sddm-greeter = {
        fprintAuth = lib.mkIf (!config.nixos.login.enable) false;
        howdy.enable = lib.mkIf (!config.nixos.login.enable) false;
      };
      login = {
        fprintAuth = false;
        howdy.enable = false;
      };

      sudo = {
        fprintAuth = fpEnabled;
        howdy.enable = faceSudoPolkitEnabled;
        # Run Howdy (IR camera) before fprintd for fast hands-free auth; 3s timeout keeps fingerprint fallback snappy.
        rules.auth.howdy.order = lib.mkIf (faceSudoPolkitEnabled && fpEnabled) (
          config.security.pam.services.sudo.rules.auth.fprintd.order - 10
        );
      };
      polkit-1 = {
        fprintAuth = fpEnabled;
        howdy.enable = faceSudoPolkitEnabled;
        rules.auth.howdy.order = lib.mkIf (faceSudoPolkitEnabled && fpEnabled) (
          config.security.pam.services.polkit-1.rules.auth.fprintd.order - 10
        );
      };
    };
  };
}
