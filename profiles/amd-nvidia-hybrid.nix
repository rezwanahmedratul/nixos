{lib, ...}: {
  nixos.hardware = {
    profile = "amd-nvidia-hybrid";
    amd.enable = lib.mkDefault true;
    nvidia = {
      enable = lib.mkDefault true;
      open = lib.mkDefault true;
      packageBranch = lib.mkDefault "stable";
      powerManagement = {
        enable = lib.mkDefault true;
        finegrained = lib.mkDefault true;
      };
      prime = {
        enable = lib.mkDefault true;
        mode = lib.mkDefault "offload";
        enableOffloadCmd = lib.mkDefault true;
        amdgpuBusId = lib.mkDefault null;
        nvidiaBusId = lib.mkDefault null;
      };
    };
    gpu.noHardwareCursors = lib.mkDefault 2;
  };
}
