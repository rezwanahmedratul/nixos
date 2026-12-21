{
  config,
  pkgs,
  ...
}: let
  hostCtx = config.desktop.host;
  wallpaperDir = hostCtx.theme.wallpaperDir;
  powerBackend = hostCtx.power.backend;
  shellPath = "${pkgs.nixos-shell}/share/nixos-desktop/shell";
in {
  home.packages = [
    pkgs.quickshell
    pkgs.nixos-shell
  ];

  home.sessionVariables = {
    NIXOS_THEME_BIN = "${pkgs.nixos-theme}/bin/nixos-theme";
    NIXOS_SHELL_PATH = shellPath;
    NIXOS_WALLPAPER_DIR = wallpaperDir;
    NIXOS_POWER_BACKEND = powerBackend;
    NIXOS_BAR_TRANSPARENT =
      if hostCtx.shell.bar.transparent
      then "1"
      else "0";
  };

  xdg.configFile."quickshell".source = shellPath;
}
