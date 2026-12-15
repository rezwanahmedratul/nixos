{lib, ...}: {
  nixos.hardware = {
    profile = "nvidia";
    nvidia = {
      enable = lib.mkDefault true;
      open = lib.mkDefault true;
      packageBranch = lib.mkDefault "stable";
      powerManagement = {
        enable = lib.mkDefault true;
        finegrained = lib.mkDefault false;
      };
    };
    gpu.noHardwareCursors = lib.mkDefault 1;
  };
}
