{
  config,
  pkgs,
  ...
}: let
  hostCtx = config.rice.host;
  wallpaperDir = hostCtx.theme.wallpaperDir;
  powerBackend = hostCtx.power.backend;
  shellPath = "${pkgs.rice-shell}/share/nixos-rice/shell";
in {
  home.packages = [
    pkgs.quickshell
    pkgs.rice-shell
  ];

  home.sessionVariables = {
    RICE_THEME_BIN = "${pkgs.rice-theme}/bin/rice-theme";
    RICE_SHELL_PATH = shellPath;
    RICE_WALLPAPER_DIR = wallpaperDir;
    RICE_POWER_BACKEND = powerBackend;
  };

  xdg.configFile."quickshell".source = shellPath;
}
