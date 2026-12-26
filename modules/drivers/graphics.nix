{
  config,
  lib,
  ...
}: let
  hwCfg = config.nixos.hardware;
  gpuCfg = hwCfg.gpu;
in {
  options.nixos.hardware = {
    smartd.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable S.M.A.R.T. disk monitoring.";
    };

    gpu = {
      drmDevices = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [];
        description = "Ordered DRM device paths for Hyprland/Aquamarine AQ_DRM_DEVICES (colon-joined when non-empty).";
      };

      noHardwareCursors = lib.mkOption {
        type = lib.types.nullOr lib.types.int;
        default = null;
        description = "Optional Hyprland cursor.no_hardware_cursors override (0, 1, or 2).";
      };
    };
  };

  config = {
    hardware = {
      graphics = {
        enable = lib.mkDefault true;
        enable32Bit = lib.mkDefault true;
      };
      enableRedistributableFirmware = lib.mkDefault true;
      i2c.enable = lib.mkDefault true;
    };

    environment.sessionVariables = lib.mkIf (gpuCfg.drmDevices != []) {
      AQ_DRM_DEVICES = lib.concatStringsSep ":" gpuCfg.drmDevices;
    };

    services.smartd = {
      enable = lib.mkDefault hwCfg.smartd.enable;
      autodetect = true;
    };
  };
}
