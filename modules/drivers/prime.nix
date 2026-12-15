{
  config,
  lib,
  ...
}: let
  hwCfg = config.nixos.hardware;
  nvidiaCfg = hwCfg.nvidia;
  primeCfg = nvidiaCfg.prime;
  hasIntelBus = primeCfg.intelBusId != null && primeCfg.intelBusId != "";
  hasAmdBus = primeCfg.amdgpuBusId != null && primeCfg.amdgpuBusId != "";
  hasNvidiaBus = primeCfg.nvidiaBusId != null && primeCfg.nvidiaBusId != "";
in {
  options.nixos.hardware.nvidia.prime = {
    enable = lib.mkEnableOption "NVIDIA Optimus PRIME hybrid GPU support";

    mode = lib.mkOption {
      type = lib.types.enum [
        "offload"
        "sync"
        "reverseSync"
      ];
      default = "offload";
      description = "NVIDIA PRIME mode (offload, sync, or reverseSync).";
    };

    enableOffloadCmd = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to provide the nvidia-offload helper command in offload/reverseSync modes.";
    };

    intelBusId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "PCI bus ID of the Intel iGPU (e.g. PCI:0:2:0) for PRIME.";
    };

    amdgpuBusId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "PCI bus ID of the AMD iGPU (e.g. PCI:5:0:0) for PRIME.";
    };

    nvidiaBusId = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "PCI bus ID of the NVIDIA dGPU (e.g. PCI:1:0:0) for PRIME.";
    };
  };

  config = {
    assertions = [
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

    hardware.nvidia.prime = lib.mkIf (nvidiaCfg.enable && primeCfg.enable) {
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
}
