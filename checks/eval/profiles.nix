{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) mkProfileHost evalClean assertFailsCleanly;

  intelCfg = (mkProfileHost ../../profiles/intel []).config;
  amdCfg = (mkProfileHost ../../profiles/amd []).config;
  amdRocmCfg = (mkProfileHost ../../profiles/amd [{nixos.hardware.amd.rocm.enable = true;}]).config;
  nvidiaCfg = (mkProfileHost ../../profiles/nvidia []).config;
  nvidiaOverrideCfg =
    (mkProfileHost ../../profiles/nvidia [
      {
        nixos.hardware.nvidia = {
          open = false;
          packageBranch = "beta";
        };
      }
    ]).config;
  nvidiaLaptopCfg =
    (mkProfileHost ../../profiles/nvidia-laptop [
      {
        nixos.hardware.nvidia.prime = {
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      }
    ]).config;
  amdNvidiaHybridCfg =
    (mkProfileHost ../../profiles/amd-nvidia-hybrid [
      {
        nixos.hardware = {
          nvidia.prime = {
            amdgpuBusId = "PCI:5:0:0";
            nvidiaBusId = "PCI:1:0:0";
          };
          gpu.drmDevices = [
            "/dev/dri/card1"
            "/dev/dri/card0"
          ];
        };
      }
    ]).config;
  primeSyncCfg =
    (mkProfileHost ../../profiles/nvidia-laptop [
      {
        nixos.hardware.nvidia.prime = {
          mode = "sync";
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      }
    ]).config;
  primeReverseSyncCfg =
    (mkProfileHost ../../profiles/amd-nvidia-hybrid [
      {
        nixos.hardware.nvidia.prime = {
          mode = "reverseSync";
          amdgpuBusId = "PCI:5:0:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      }
    ]).config;
  vmSynthCfg = (mkProfileHost ../../profiles/vm []).config;

  badNvidiaLaptopNullCfg = (mkProfileHost ../../profiles/nvidia-laptop []).config;
  badNvidiaLaptopPartialCfg = (mkProfileHost ../../profiles/nvidia-laptop [{nixos.hardware.nvidia.prime.intelBusId = "PCI:0:2:0";}]).config;
  badAmdHybridNullCfg = (mkProfileHost ../../profiles/amd-nvidia-hybrid []).config;

  intelDrv = evalClean "intel" intelCfg;
  amdDrv = evalClean "amd" amdCfg;
  amdRocmDrv = evalClean "amd-rocm" amdRocmCfg;
  nvidiaDrv = evalClean "nvidia" nvidiaCfg;
  nvidiaOverrideDrv = evalClean "nvidia-override" nvidiaOverrideCfg;
  nvidiaLaptopDrv = evalClean "nvidia-laptop" nvidiaLaptopCfg;
  amdNvidiaHybridDrv = evalClean "amd-nvidia-hybrid" amdNvidiaHybridCfg;
  primeSyncDrv = evalClean "prime-sync" primeSyncCfg;
  primeReverseSyncDrv = evalClean "prime-reverse-sync" primeReverseSyncCfg;
  vmSynthDrv = evalClean "vm-synth" vmSynthCfg;
in {
  eval-profiles =
    assert lib.assertMsg (intelCfg.nixos.hardware.profile == "intel") "intel profile mismatch";
    assert lib.assertMsg (amdCfg.nixos.hardware.profile == "amd") "amd profile mismatch";
    assert lib.assertMsg amdCfg.nixos.hardware.amd.enable "amd hardware must be enabled";
    assert lib.assertMsg (!amdCfg.nixos.hardware.amd.rocm.enable) "amd rocm must default to false";
    assert lib.assertMsg (amdCfg.services.xserver.videoDrivers == ["amdgpu"]) "amd videoDrivers must be [amdgpu]";
    assert lib.assertMsg ((amdCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "radeonsi") "amd must set LIBVA_DRIVER_NAME=radeonsi";
    assert lib.assertMsg (!(lib.any (r: lib.hasInfix "/opt/rocm/hip" r) amdCfg.systemd.tmpfiles.rules)) "amd without rocm must not create /opt/rocm/hip";
    assert lib.assertMsg (lib.any (r: lib.hasInfix "/opt/rocm/hip" r && lib.hasInfix "clr" r) amdRocmCfg.systemd.tmpfiles.rules) "amd with rocm must create /opt/rocm/hip tmpfiles symlink to rocmPackages.clr";
    assert lib.assertMsg (nvidiaCfg.nixos.hardware.profile == "nvidia") "nvidia profile mismatch";
    assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.enable "nvidia hardware must be enabled";
    assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.open "nvidia open must default to true";
    assert lib.assertMsg (nvidiaCfg.nixos.hardware.nvidia.packageBranch == "stable") "nvidia packageBranch must default to stable";
    assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.powerManagement.enable "nvidia powerManagement.enable must default to true";
    assert lib.assertMsg (!nvidiaCfg.nixos.hardware.nvidia.powerManagement.finegrained) "nvidia finegrained must default to false";
    assert lib.assertMsg (nvidiaCfg.services.xserver.videoDrivers == ["nvidia"]) "nvidia videoDrivers must be [nvidia]";
    assert lib.assertMsg (nvidiaCfg.hardware.nvidia.open == true && nvidiaCfg.hardware.nvidia.modesetting.enable && nvidiaCfg.hardware.nvidia.powerManagement.enable && nvidiaCfg.hardware.nvidia.nvidiaSettings) "nvidia hardware.nvidia defaults mismatch";
    assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "nvidia") "nvidia must set LIBVA_DRIVER_NAME=nvidia";
    assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.GBM_BACKEND or "") == "nvidia-drm") "nvidia must set GBM_BACKEND=nvidia-drm";
    assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.__GLX_VENDOR_LIBRARY_NAME or "") == "nvidia") "nvidia must set __GLX_VENDOR_LIBRARY_NAME=nvidia";
    assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.NVD_BACKEND or "") == "direct") "nvidia must set NVD_BACKEND=direct";
    assert lib.assertMsg (nvidiaCfg.nixos.hardware.gpu.noHardwareCursors == 1) "nvidia noHardwareCursors must be 1";
    assert lib.assertMsg (nvidiaOverrideCfg.hardware.nvidia.open == false) "nvidia open override must apply";
    assert lib.assertMsg (nvidiaOverrideCfg.hardware.nvidia.package == nvidiaOverrideCfg.boot.kernelPackages.nvidiaPackages.beta) "nvidia packageBranch override must select beta package";
    # nvidia-laptop
    assert lib.assertMsg (nvidiaLaptopCfg.nixos.hardware.profile == "nvidia-laptop") "nvidia-laptop profile mismatch";
    assert lib.assertMsg (nvidiaLaptopCfg.services.xserver.videoDrivers == ["nvidia"]) "nvidia-laptop videoDrivers must be [nvidia]";
    assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.open == true && nvidiaLaptopCfg.hardware.nvidia.powerManagement.enable && nvidiaLaptopCfg.hardware.nvidia.powerManagement.finegrained) "nvidia-laptop power/open defaults mismatch";
    assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.prime.offload.enable && nvidiaLaptopCfg.hardware.nvidia.prime.offload.enableOffloadCmd) "nvidia-laptop PRIME offload mismatch";
    assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.prime.intelBusId == "PCI:0:2:0" && nvidiaLaptopCfg.hardware.nvidia.prime.nvidiaBusId == "PCI:1:0:0") "nvidia-laptop PRIME bus IDs mismatch";
    assert lib.assertMsg ((nvidiaLaptopCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "iHD") "nvidia-laptop must set LIBVA_DRIVER_NAME=iHD";
    assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? GBM_BACKEND)) "nvidia-laptop must omit global GBM_BACKEND";
    assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "nvidia-laptop must omit global __GLX_VENDOR_LIBRARY_NAME";
    assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? NVD_BACKEND)) "nvidia-laptop must omit global NVD_BACKEND";
    assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? AQ_DRM_DEVICES)) "nvidia-laptop must omit AQ_DRM_DEVICES when drmDevices is empty";
    assert lib.assertMsg (nvidiaLaptopCfg.nixos.hardware.gpu.noHardwareCursors == 2) "nvidia-laptop noHardwareCursors must be 2";
    # amd-nvidia-hybrid
    assert lib.assertMsg (amdNvidiaHybridCfg.nixos.hardware.profile == "amd-nvidia-hybrid") "amd-nvidia-hybrid profile mismatch";
    assert lib.assertMsg (amdNvidiaHybridCfg.services.xserver.videoDrivers == ["nvidia"]) "amd-nvidia-hybrid videoDrivers must be [nvidia]";
    assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.open == true && amdNvidiaHybridCfg.hardware.nvidia.powerManagement.enable && amdNvidiaHybridCfg.hardware.nvidia.powerManagement.finegrained) "amd-nvidia-hybrid power/open defaults mismatch";
    assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.prime.offload.enable && amdNvidiaHybridCfg.hardware.nvidia.prime.offload.enableOffloadCmd) "amd-nvidia-hybrid PRIME offload mismatch";
    assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.prime.amdgpuBusId == "PCI:5:0:0" && amdNvidiaHybridCfg.hardware.nvidia.prime.nvidiaBusId == "PCI:1:0:0") "amd-nvidia-hybrid PRIME bus IDs mismatch";
    assert lib.assertMsg ((amdNvidiaHybridCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "radeonsi") "amd-nvidia-hybrid must set LIBVA_DRIVER_NAME=radeonsi";
    assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? GBM_BACKEND)) "amd-nvidia-hybrid must omit global GBM_BACKEND";
    assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "amd-nvidia-hybrid must omit global __GLX_VENDOR_LIBRARY_NAME";
    assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? NVD_BACKEND)) "amd-nvidia-hybrid must omit global NVD_BACKEND";
    assert lib.assertMsg ((amdNvidiaHybridCfg.environment.sessionVariables.AQ_DRM_DEVICES or "") == "/dev/dri/card1:/dev/dri/card0") "amd-nvidia-hybrid must join drmDevices into AQ_DRM_DEVICES";
    assert lib.assertMsg (amdNvidiaHybridCfg.nixos.hardware.gpu.noHardwareCursors == 2) "amd-nvidia-hybrid noHardwareCursors must be 2";
    # PRIME sync and reverseSync modes
    assert lib.assertMsg (primeSyncCfg.hardware.nvidia.prime.sync.enable && !primeSyncCfg.hardware.nvidia.prime.offload.enable && !primeSyncCfg.hardware.nvidia.powerManagement.finegrained) "prime.mode=sync mismatch";
    assert lib.assertMsg (!(primeSyncCfg.environment.sessionVariables ? GBM_BACKEND) && !(primeSyncCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "prime.mode=sync must still omit global GBM_BACKEND and __GLX_VENDOR_LIBRARY_NAME";
    assert lib.assertMsg (primeReverseSyncCfg.hardware.nvidia.prime.reverseSync.enable && primeReverseSyncCfg.hardware.nvidia.prime.offload.enableOffloadCmd && !primeReverseSyncCfg.hardware.nvidia.prime.sync.enable) "prime.mode=reverseSync mismatch";
    # Negative PRIME null bus ID assertions
    assert assertFailsCleanly "nvidia-laptop-null-bus" badNvidiaLaptopNullCfg;
    assert assertFailsCleanly "nvidia-laptop-partial-bus" badNvidiaLaptopPartialCfg;
    assert assertFailsCleanly "amd-nvidia-hybrid-null-bus" badAmdHybridNullCfg;
      pkgs.runCommand "eval-profiles" {} ''
        printf '%s\n' \
          ${lib.escapeShellArg intelDrv} \
          ${lib.escapeShellArg amdDrv} \
          ${lib.escapeShellArg amdRocmDrv} \
          ${lib.escapeShellArg nvidiaDrv} \
          ${lib.escapeShellArg nvidiaOverrideDrv} \
          ${lib.escapeShellArg nvidiaLaptopDrv} \
          ${lib.escapeShellArg amdNvidiaHybridDrv} \
          ${lib.escapeShellArg primeSyncDrv} \
          ${lib.escapeShellArg primeReverseSyncDrv} \
          ${lib.escapeShellArg vmSynthDrv} > $out
      '';
}
