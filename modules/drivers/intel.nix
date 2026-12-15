{
  config,
  lib,
  pkgs,
  ...
}: let
  hwCfg = config.nixos.hardware;
  isStandaloneNvidia = hwCfg.nvidia.enable && !hwCfg.nvidia.prime.enable;
in {
  options.nixos.hardware.intel = {
    enable = lib.mkEnableOption "Intel GPU drivers and VA-API/QuickSync media acceleration";
  };

  config = {
    assertions = [
      {
        assertion = !(hwCfg.intel.enable && hwCfg.amd.enable);
        message = "nixos.hardware.intel.enable and nixos.hardware.amd.enable cannot both be true.";
      }
    ];

    hardware.graphics.extraPackages = lib.mkIf hwCfg.intel.enable (with pkgs; [
      intel-media-driver
      vpl-gpu-rt
      intel-vaapi-driver
    ]);

    environment.sessionVariables = lib.mkIf (hwCfg.intel.enable && !isStandaloneNvidia) {
      LIBVA_DRIVER_NAME = "iHD";
    };
  };
}
