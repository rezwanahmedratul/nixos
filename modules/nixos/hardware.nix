{
  config,
  lib,
  ...
}: {
  hardware = {
    graphics = {
      enable = lib.mkDefault true;
      enable32Bit = lib.mkDefault true;
    };
    enableRedistributableFirmware = lib.mkDefault true;
  };

  services = {
    smartd = {
      enable = lib.mkDefault config.nixos.hardware.smartd.enable;
      autodetect = true;
    };

    qemuGuest.enable = lib.mkIf config.nixos.hardware.vm.guestServices.enable (lib.mkDefault true);
    spice-vdagentd.enable = lib.mkIf config.nixos.hardware.vm.guestServices.enable (lib.mkDefault true);
    spice-webdavd.enable = lib.mkDefault false;
  };
}
