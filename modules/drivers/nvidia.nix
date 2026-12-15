{
  config,
  lib,
  ...
}: let
  hwCfg = config.nixos.hardware;
  nvidiaCfg = hwCfg.nvidia;
  primeCfg = nvidiaCfg.prime;
  isStandaloneNvidia = nvidiaCfg.enable && !primeCfg.enable;
in {
  options.nixos.hardware.nvidia = {
    enable = lib.mkEnableOption "NVIDIA proprietary/open GPU drivers";

    open = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to use the open-source NVIDIA kernel module.";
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
  };

  config = lib.mkIf nvidiaCfg.enable {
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
  };
}
