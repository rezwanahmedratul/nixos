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

      consoleTheme.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to theme the Boot Console (Linux virtual console 16-color palette) from the active wallpaper.";
      };
    };

    system = {
      oomd.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable systemd-oomd targeting only user app.slice so the compositor (session.slice) is never killed.";
      };
    };

    nix = {
      maxJobs = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Optional cap on nix.settings.max-jobs to limit peak build RAM.";
      };

      cores = lib.mkOption {
        type = lib.types.nullOr lib.types.ints.positive;
        default = null;
        description = "Optional cap on nix.settings.cores per derivation build to limit peak build RAM.";
      };
    };

    services = {
      kdeconnect.enable = lib.mkEnableOption "KDE Connect daemon and desktop integration";
    };
  };

  config = {
    nixpkgs = {
      config = {
        allowUnfree = lib.mkDefault true;
      };
      overlays = [
        inputs.antigravity-nix.overlays.default
        inputs.llm-agents.overlays.shared-nixpkgs
      ];
    };

    nix.settings =
      {
        experimental-features = [
          "nix-command"
          "flakes"
        ];
        auto-optimise-store = true;
        extra-substituters = [
          "https://cache.numtide.com"
          "https://hyprland.cachix.org"
          "https://nix-community.cachix.org"
          "https://vicinae.cachix.org"
        ];
        extra-trusted-public-keys = [
          "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
          "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
          "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
          "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
        ];
        allowed-users = [config.nixos.user];
      }
      // lib.optionalAttrs (config.nixos.nix.maxJobs != null) {
        max-jobs = config.nixos.nix.maxJobs;
      }
      // lib.optionalAttrs (config.nixos.nix.cores != null) {
        cores = config.nixos.nix.cores;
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
        description = lib.mkIf (config.nixos.userFullName != null) config.nixos.userFullName;
        shell = pkgs.zsh;
        extraGroups = [
          "wheel"
          "networkmanager"
          "video"
          "input"
          "i2c"
        ];
      };
    };

    programs = {
      dconf.enable = lib.mkDefault true;
      zsh.enable = lib.mkDefault true;
      kdeconnect.enable = lib.mkDefault config.nixos.services.kdeconnect.enable;
      nix-ld.enable = lib.mkDefault true;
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

    console = lib.mkMerge [
      {keyMap = config.nixos.locale.keyMap;}
      (lib.mkIf config.nixos.boot.consoleTheme.enable {
        colors = let
          consoleColorsTpl = pkgs.writeText "nixos-console-colors.json.tpl" ''
            [
              "{{colors.surface.default.hex_stripped}}",
              "{{colors.error.default.hex_stripped}}",
              "{{colors.tertiary.default.hex_stripped}}",
              "{{colors.secondary.default.hex_stripped}}",
              "{{colors.primary.default.hex_stripped}}",
              "{{colors.on_tertiary_container.default.hex_stripped}}",
              "{{colors.on_primary_container.default.hex_stripped}}",
              "{{colors.on_surface_variant.default.hex_stripped}}",
              "{{colors.outline.default.hex_stripped}}",
              "{{colors.error.default.hex_stripped}}",
              "{{colors.tertiary.default.hex_stripped}}",
              "{{colors.secondary.default.hex_stripped}}",
              "{{colors.primary.default.hex_stripped}}",
              "{{colors.on_tertiary_container.default.hex_stripped}}",
              "{{colors.on_primary_container.default.hex_stripped}}",
              "{{colors.on_surface.default.hex_stripped}}"
            ]
          '';
          matugenCfg = pkgs.writeText "nixos-console-matugen.toml" ''
            [config]

            [templates.console_colors]
            input_path = "${consoleColorsTpl}"
            output_path = "/console-colors.json"
          '';
          consoleColorsJson =
            pkgs.runCommand "nixos-console-colors.json" {
              nativeBuildInputs = [pkgs.matugen];
            } ''
              mkdir -p stage
              matugen image ${lib.escapeShellArg "${config.nixos.theme.wallpaper}"} \
                -m ${lib.escapeShellArg config.nixos.theme.mode} \
                -t ${lib.escapeShellArg "scheme-${config.nixos.theme.scheme}"} \
                --source-color-index 0 \
                --config ${matugenCfg} \
                --prefix stage \
                --quiet
              cp stage/console-colors.json "$out"
            '';
        in
          builtins.fromJSON (builtins.readFile consoleColorsJson);
      })
    ];

    systemd = lib.mkMerge [
      (lib.mkIf config.nixos.system.oomd.enable {
        oomd = {
          enable = true;
          # Never mark root, system, or user@.service / session.slice as kill
          # candidates; only user app.slice apps should be eligible for oomd.
          enableRootSlice = false;
          enableSystemSlice = false;
          enableUserSlices = false;
        };
        user.slices."app".sliceConfig = {
          # Pressure-only trigger (no swap kill) so runaway apps are killed
          # instead of idle apps holding cold swapped pages.
          ManagedOOMMemoryPressure = "kill";
        };
      })
      (lib.mkIf config.nixos.boot.consoleTheme.enable {
        tmpfiles.rules = [
          "d /var/lib/nixos-console 0755 ${config.nixos.user} users -"
        ];

        services.nixos-console-theme = {
          description = "Apply runtime-synced Boot Console palette via setvtrgb";
          wantedBy = ["multi-user.target"];
          after = ["local-fs.target" "systemd-vconsole-setup.service"];
          before = ["display-manager.service" "getty@tty1.service"];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
          };
          script = ''
            set -euo pipefail
            vtrgb="/var/lib/nixos-console/vtrgb"
            if [ ! -f "$vtrgb" ] || [ -L "$vtrgb" ]; then
              exit 0
            fi
            if ${pkgs.gawk}/bin/awk -F',' '
              NF != 16 { bad = 1 }
              {
                for (i = 1; i <= NF; i++) {
                  if ($i !~ /^[0-9]+$/ || $i + 0 < 0 || $i + 0 > 255) bad = 1
                }
              }
              END { exit (NR == 3 && !bad ? 0 : 1) }
            ' "$vtrgb"; then
              ${pkgs.kbd}/bin/setvtrgb "$vtrgb"
            else
              echo "nixos-console-theme: ignoring invalid $vtrgb (keeping declarative console.colors)" >&2
            fi
          '';
        };
      })
    ];

    system.stateVersion = config.nixos.stateVersion;
  };
}
