{
  config,
  lib,
  ...
}: {
  programs.localsend.enable = lib.mkIf config.nixos.apps.localsend.enable true;
}
