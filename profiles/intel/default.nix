{lib, ...}: {
  nixos.hardware = {
    profile = "intel";
    intel.enable = lib.mkDefault true;
  };
}
