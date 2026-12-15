{
  config,
  lib,
  ...
}: let
  vmCfg = config.nixos.hardware.vm;
in {
  options.nixos.hardware.vm = {
    guestServices.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to enable QEMU and SPICE guest services.";
    };

    softwareRender = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Whether to allow software rendering in VM environments.";
    };
  };

  config.services = {
    qemuGuest.enable = lib.mkIf vmCfg.guestServices.enable (lib.mkDefault true);
    spice-vdagentd.enable = lib.mkIf vmCfg.guestServices.enable (lib.mkDefault true);
    spice-webdavd.enable = lib.mkDefault false;
  };
}
