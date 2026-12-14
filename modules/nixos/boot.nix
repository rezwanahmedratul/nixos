{
  config,
  lib,
  pkgs,
  ...
}: {
  boot = {
    kernelPackages = lib.mkDefault pkgs.linuxPackages_latest;
    loader = {
      systemd-boot.enable = lib.mkDefault config.nixos.boot.systemdBoot.enable;
      efi.canTouchEfiVariables = lib.mkDefault config.nixos.boot.efiCanTouchVariables;
    };
    plymouth.enable = lib.mkDefault config.nixos.boot.plymouth.enable;
  };
}
