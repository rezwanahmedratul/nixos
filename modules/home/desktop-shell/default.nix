{
  config,
  lib,
  pkgs,
  ...
}: let
  shellPath = config.desktop.shellEnv.NIXOS_SHELL_PATH;
  nightLightEnabled = ((config.desktop.host.desktopShell or {}).nightLight or {}).enable or false;
in {
  home.packages =
    [
      pkgs.quickshell
      pkgs.nixos-shell
      pkgs.quicky
      pkgs.curl
      pkgs.iw
      pkgs.qrencode
      pkgs.zenity
    ]
    ++ lib.optional nightLightEnabled pkgs.hyprsunset;

  home.sessionVariables = config.desktop.shellEnv;

  xdg.configFile."quickshell".source = shellPath;
}
