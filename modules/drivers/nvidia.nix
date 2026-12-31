{
  config,
  lib,
  pkgs,
  ...
}: let
  hwCfg = config.nixos.hardware;
  nvidiaCfg = hwCfg.nvidia;
  primeCfg = nvidiaCfg.prime;
  isStandaloneNvidia = nvidiaCfg.enable && !primeCfg.enable;
  isNvidiaProfile = lib.elem hwCfg.profile [
    "nvidia"
    "nvidia-laptop"
    "amd-nvidia-hybrid"
  ];
  hooksCfg = nvidiaCfg.hibernateHooks;

  forceIgpuHook = pkgs.writeShellApplication {
    name = "nixos-nvidia-force-igpu";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
    ];
    text = ''
      # Switch hybrid NVIDIA dGPU through Vfio around hibernate so the nvidia
      # driver does not abort resume with -EIO on a powered-off dGPU, and
      # restore Integrated mode post-wake when supergfxctl is installed.
      set -euo pipefail

      restore_marker=/run/nixos-force-igpu-integrated
      action="''${1:-}"
      sleep_action="''${SYSTEMD_SLEEP_ACTION:-''${2:-}}"

      command -v supergfxctl >/dev/null 2>&1 || exit 0

      switch_mode() {
        local expected="$1" current
        if ! timeout --kill-after=1s 3s supergfxctl -m "$expected"; then
          echo "Could not request GPU transition to $expected mode" >&2
          return 1
        fi
        for _ in $(seq 1 10); do
          if current=$(timeout --kill-after=1s 2s supergfxctl -g 2>/dev/null) &&
            [[ "$current" == "$expected" ]]; then
            return 0
          fi
          sleep 1
        done
        echo "Could not confirm GPU transition to $expected mode" >&2
        return 1
      }

      case "$action" in
        pre)
          [[ "$sleep_action" == "hibernate" ]] || exit 0
          if [[ -L "$restore_marker" ]]; then
            exit 1
          elif [[ ! -f "$restore_marker" ]]; then
            grep -Eq '"mode"[[:space:]]*:[[:space:]]*"Integrated"' /etc/supergfxd.conf 2>/dev/null || exit 0
            install -m 0600 -o root -g root -T /dev/null "$restore_marker"
          fi
          switch_mode Vfio
          ;;
        post)
          [[ -f "$restore_marker" && ! -L "$restore_marker" ]] || exit 0
          trap 'rm -f -- "$restore_marker"' EXIT
          sleep 4
          switch_mode Vfio
          switch_mode Integrated
          ;;
      esac
    '';
  };

  kbdBacklightHibernateHook = pkgs.writeShellApplication {
    name = "nixos-kbd-backlight-hibernate";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.brightnessctl
    ];
    text = ''
      # Turn off *kbd_backlight* LEDs before hibernate to prevent ASUS/hybrid
      # keyboard controllers from hanging during S4 power-off.
      set -euo pipefail

      action="''${1:-}"
      sleep_action="''${SYSTEMD_SLEEP_ACTION:-''${2:-}}"

      if [[ "$action" == "pre" && "$sleep_action" == "hibernate" ]]; then
        for candidate in /sys/class/leds/*kbd_backlight*; do
          if [[ -e "$candidate" ]]; then
            device="$(basename "$candidate")"
            brightnessctl -d "$device" set 0 >/dev/null 2>&1 || true
          fi
        done
      fi
    '';
  };
in {
  options.nixos.hardware.nvidia = {
    enable = lib.mkEnableOption "NVIDIA proprietary/open GPU drivers";

    open = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to use the open-source NVIDIA kernel module (Turing/RTX 20xx and newer; set false for pre-Turing GPUs).";
    };

    packageBranch = lib.mkOption {
      type = lib.types.enum [
        "stable"
        "production"
        "beta"
      ];
      default = "stable";
      description = "NVIDIA driver package branch in boot.kernelPackages.nvidiaPackages.";
    };

    powerManagement = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable NVIDIA systemd power management.";
      };

      finegrained = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable runtime D3 fine-grained power management (PRIME offload).";
      };
    };

    hibernateHooks = {
      forceIgpu.enable = lib.mkOption {
        type = lib.types.bool;
        default = isNvidiaProfile && primeCfg.enable;
        description = "Install supergfxctl Vfio-to-Integrated pre-hibernate/post-resume sleep hook on hybrid NVIDIA profiles.";
      };

      keyboardBacklight.enable = lib.mkOption {
        type = lib.types.bool;
        default = isNvidiaProfile;
        description = "Install *kbd_backlight* pre-hibernate sleep hook on NVIDIA profiles to prevent ASUS S4 shutdown hangs.";
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf nvidiaCfg.enable {
      hardware.nvidia = {
        modesetting.enable = lib.mkDefault true;
        open = lib.mkDefault nvidiaCfg.open;
        package = lib.mkDefault config.boot.kernelPackages.nvidiaPackages.${nvidiaCfg.packageBranch};
        powerManagement = {
          enable = lib.mkDefault nvidiaCfg.powerManagement.enable;
          finegrained = lib.mkDefault (nvidiaCfg.powerManagement.finegrained && primeCfg.enable && primeCfg.mode == "offload");
        };
        nvidiaSettings = lib.mkDefault true;
      };

      services.xserver.videoDrivers = ["nvidia"];

      environment.sessionVariables = lib.mkIf isStandaloneNvidia {
        LIBVA_DRIVER_NAME = "nvidia";
        GBM_BACKEND = "nvidia-drm";
        __GLX_VENDOR_LIBRARY_NAME = "nvidia";
        NVD_BACKEND = "direct";
      };
    })

    (lib.mkIf hooksCfg.forceIgpu.enable {
      environment.etc."systemd/system-sleep/nixos-nvidia-force-igpu" = {
        source = "${forceIgpuHook}/bin/nixos-nvidia-force-igpu";
        mode = "0755";
      };
    })

    (lib.mkIf hooksCfg.keyboardBacklight.enable {
      environment.etc."systemd/system-sleep/nixos-kbd-backlight-hibernate" = {
        source = "${kbdBacklightHibernateHook}/bin/nixos-kbd-backlight-hibernate";
        mode = "0755";
      };
    })
  ];
}
