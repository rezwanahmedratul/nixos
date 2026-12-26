{
  config,
  pkgs,
  ...
}: let
  shellPath = config.desktop.shellEnv.NIXOS_SHELL_PATH;
in {
  home.packages = [
    pkgs.quickshell
    pkgs.nixos-shell
    pkgs.quicky
    pkgs.curl
    pkgs.iw
    pkgs.qrencode
    pkgs.zenity
  ];

  home.sessionVariables = config.desktop.shellEnv;

  xdg.configFile."quickshell".source = shellPath;
}
