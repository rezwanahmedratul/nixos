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
        # Static fallback palette avoids IFD (matugen runs at runtime via nixos-console-theme).
        colors = [
          "111318"
          "ffb4ab"
          "d6bee4"
          "bec6dc"
          "aac7ff"
          "f2daff"
          "d8e2ff"
          "c4c6d0"
          "8e9099"
          "ffb4ab"
          "d6bee4"
          "bec6dc"
          "aac7ff"
          "f2daff"
          "d8e2ff"
          "e2e2e9"
        ];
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
            # Open once with O_NOFOLLOW|O_NONBLOCK into a root-owned temp file to
            # eliminate symlink-swap TOCTOU and FIFO-open hangs before calling setvtrgb.
            ${pkgs.python3}/bin/python3 - "$vtrgb" "${pkgs.kbd}/bin/setvtrgb" <<'PY'
            import errno
            import os
            import re
            import stat
            import subprocess
            import sys
            import tempfile

            vtrgb_path, setvtrgb_bin = sys.argv[1], sys.argv[2]
            flags = os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK
            try:
                fd = os.open(vtrgb_path, flags)
            except OSError as exc:
                if exc.errno in (errno.ENOENT, errno.ELOOP):
                    sys.exit(0)
                print(f"nixos-console-theme: failed to open {vtrgb_path}: {exc}", file=sys.stderr)
                sys.exit(0)

            try:
                st = os.fstat(fd)
                if not stat.S_ISREG(st.st_mode) or st.st_size > 4096:
                    print(f"nixos-console-theme: ignoring non-regular or oversized {vtrgb_path}", file=sys.stderr)
                    sys.exit(0)
                raw = os.read(fd, 4097)
            finally:
                os.close(fd)

            if len(raw) > 4096:
                print(f"nixos-console-theme: ignoring oversized {vtrgb_path}", file=sys.stderr)
                sys.exit(0)

            lines = raw.decode("ascii", errors="replace").splitlines()
            valid = len(lines) == 3
            if valid:
                for line in lines:
                    parts = line.split(",")
                    if len(parts) != 16 or not all(re.fullmatch(r"[0-9]+", p) and 0 <= int(p) <= 255 for p in parts):
                        valid = False
                        break

            if not valid:
                print(f"nixos-console-theme: ignoring invalid {vtrgb_path} (keeping declarative console.colors)", file=sys.stderr)
                sys.exit(0)

            fd_tmp, tmp_path = tempfile.mkstemp(prefix="nixos-vtrgb-", dir="/run")
            try:
                with os.fdopen(fd_tmp, "w", encoding="ascii") as tmp:
                    tmp.write("\n".join(lines) + "\n")
                subprocess.run([setvtrgb_bin, tmp_path], check=True)
            finally:
                try:
                    os.unlink(tmp_path)
                except OSError:
                    pass
            PY
          '';
        };
      })
    ];

    system.stateVersion = config.nixos.stateVersion;
  };
}
