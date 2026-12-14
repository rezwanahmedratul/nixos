{lib, ...}: {
  nixos.hardware = {
    profile = "vm";
    vm.guestServices.enable = lib.mkDefault true;
    smartd.enable = lib.mkDefault false;
  };
}
