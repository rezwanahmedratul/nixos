{
  config,
  lib,
  pkgs,
  ...
}: let
  hwCfg = config.nixos.hardware;
  nvidiaCfg = hwCfg.nvidia;
  primeCfg = nvidiaCfg.prime;
  gpuCfg = hwCfg.gpu;
  isHybridNvidia = nvidiaCfg.enable && primeCfg.enable;
  isStandaloneNvidia = nvidiaCfg.enable && !primeCfg.enable;
  hasIntelBus = primeCfg.intelBusId != null && primeCfg.intelBusId != "";
  hasAmdBus = primeCfg.amdgpuBusId != null && primeCfg.amdgpuBusId != "";
  hasNvidiaBus = primeCfg.nvidiaBusId != null && primeCfg.nvidiaBusId != "";
in {
  assertions = [
    {
      assertion = !(hwCfg.intel.enable && hwCfg.amd.enable);
      message = "nixos.hardware.intel.enable and nixos.hardware.amd.enable cannot both be true.";
    }
    {
      assertion = primeCfg.enable -> hasNvidiaBus;
      message = "nixos.hardware.nvidia.prime.nvidiaBusId must be set (non-null PCI bus ID) when PRIME is enabled.";
    }
    {
      assertion = primeCfg.enable -> (hasIntelBus != hasAmdBus);
      message = "When PRIME is enabled, set exactly one of nixos.hardware.nvidia.prime.intelBusId or amdgpuBusId (non-null).";
    }
    {
      assertion = (hwCfg.profile == "nvidia-laptop") -> (primeCfg.enable && hasIntelBus && hasNvidiaBus);
      message = "nvidia-laptop Profile requires non-null nixos.hardware.nvidia.prime.intelBusId and nvidiaBusId.";
    }
    {
      assertion = (hwCfg.profile == "amd-nvidia-hybrid") -> (primeCfg.enable && hasAmdBus && hasNvidiaBus);
      message = "amd-nvidia-hybrid Profile requires non-null nixos.hardware.nvidia.prime.amdgpuBusId and nvidiaBusId.";
    }
  ];

  hardware = {
    graphics = {
      enable = lib.mkDefault true;
      enable32Bit = lib.mkDefault true;
      extraPackages =
        lib.optionals hwCfg.intel.enable (with pkgs; [
          intel-media-driver
          vpl-gpu-rt
          intel-vaapi-driver
        ])
        ++ lib.optionals (hwCfg.amd.enable && hwCfg.amd.rocm.enable) [
          pkgs.rocmPackages.clr
        ];
    };
    enableRedistributableFirmware = lib.mkDefault true;

    nvidia = lib.mkIf nvidiaCfg.enable {
      modesetting.enable = lib.mkDefault true;
      open = lib.mkDefault nvidiaCfg.open;
      package = lib.mkDefault config.boot.kernelPackages.nvidiaPackages.${nvidiaCfg.packageBranch};
      powerManagement = {
        enable = lib.mkDefault nvidiaCfg.powerManagement.enable;
        finegrained = lib.mkDefault (nvidiaCfg.powerManagement.finegrained && primeCfg.enable && primeCfg.mode == "offload");
      };
      nvidiaSettings = lib.mkDefault true;

      prime = lib.mkIf primeCfg.enable {
        offload = {
          enable = lib.mkIf (primeCfg.mode == "offload") true;
          enableOffloadCmd = lib.mkIf (primeCfg.mode == "offload" || primeCfg.mode == "reverseSync") primeCfg.enableOffloadCmd;
        };
        sync.enable = lib.mkIf (primeCfg.mode == "sync") true;
        reverseSync.enable = lib.mkIf (primeCfg.mode == "reverseSync") true;
        intelBusId = lib.mkIf hasIntelBus (lib.mkDefault primeCfg.intelBusId);
        amdgpuBusId = lib.mkIf hasAmdBus (lib.mkDefault primeCfg.amdgpuBusId);
        nvidiaBusId = lib.mkIf hasNvidiaBus (lib.mkDefault primeCfg.nvidiaBusId);
      };
    };
  };

  environment.sessionVariables = lib.mkMerge [
    (lib.mkIf (hwCfg.intel.enable && !isStandaloneNvidia) {
      LIBVA_DRIVER_NAME = "iHD";
    })
    (lib.mkIf (hwCfg.amd.enable && !isStandaloneNvidia) {
      LIBVA_DRIVER_NAME = "radeonsi";
    })
    (lib.mkIf isStandaloneNvidia {
      LIBVA_DRIVER_NAME = "nvidia";
      GBM_BACKEND = "nvidia-drm";
      __GLX_VENDOR_LIBRARY_NAME = "nvidia";
      NVD_BACKEND = "direct";
    })
    (lib.mkIf (gpuCfg.drmDevices != []) {
      AQ_DRM_DEVICES = lib.concatStringsSep ":" gpuCfg.drmDevices;
    })
  ];

  systemd.tmpfiles.rules = lib.mkIf (hwCfg.amd.enable && hwCfg.amd.rocm.enable) [
    "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
  ];

  services = {
    xserver.videoDrivers =
      if nvidiaCfg.enable
      then ["nvidia"]
      else lib.mkIf hwCfg.amd.enable ["amdgpu"];

    smartd = {
      enable = lib.mkDefault hwCfg.smartd.enable;
      autodetect = true;
    };

    qemuGuest.enable = lib.mkIf hwCfg.vm.guestServices.enable (lib.mkDefault true);
    spice-vdagentd.enable = lib.mkIf hwCfg.vm.guestServices.enable (lib.mkDefault true);
    spice-webdavd.enable = lib.mkDefault false;
  };
}
