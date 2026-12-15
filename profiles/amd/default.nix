{lib, ...}: {
  nixos.hardware = {
    profile = "amd";
    amd = {
      enable = lib.mkDefault true;
      rocm.enable = lib.mkDefault false;
    };
  };
}
