{
  config,
  lib,
  pkgs,
  ...
}: let
  hwCfg = config.nixos.hardware;
  isStandaloneNvidia = hwCfg.nvidia.enable && !hwCfg.nvidia.prime.enable;
in {
  options.nixos.hardware.amd = {
    enable = lib.mkEnableOption "AMD GPU (amdgpu) drivers and VA-API acceleration";
    rocm.enable = lib.mkEnableOption "ROCm HIP runtime and /opt/rocm/hip tmpfiles symlink";
  };

  config = {
    hardware.graphics.extraPackages = lib.mkIf (hwCfg.amd.enable && hwCfg.amd.rocm.enable) [
      pkgs.rocmPackages.clr
    ];

    systemd.tmpfiles.rules = lib.mkIf (hwCfg.amd.enable && hwCfg.amd.rocm.enable) [
      "L+    /opt/rocm/hip   -    -    -     -    ${pkgs.rocmPackages.clr}"
    ];

    environment.sessionVariables = lib.mkIf (hwCfg.amd.enable && !isStandaloneNvidia) {
      LIBVA_DRIVER_NAME = "radeonsi";
    };

    services.xserver.videoDrivers = lib.mkIf (hwCfg.amd.enable && !hwCfg.nvidia.enable) ["amdgpu"];
  };
}
