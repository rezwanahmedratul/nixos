{
  config,
  pkgs,
  ...
}: let
  hostCtx = config.desktop.host;
  fallbackWallpaperDir = hostCtx.theme.wallpaperDir;
  writableWallpaperDir =
    if hostCtx.theme.writableWallpaperDir != null
    then hostCtx.theme.writableWallpaperDir
    else "${config.home.homeDirectory}/nixos-desktop/wallpaper";
  powerBackend = hostCtx.power.backend;
  hyprCfg = hostCtx.hyprland;
  shellPath = "${pkgs.nixos-shell}/share/nixos-desktop/shell";
in {
  home.packages = [
    pkgs.quickshell
    pkgs.nixos-shell
    pkgs.curl
    pkgs.zenity
  ];

  home.sessionVariables = {
    NIXOS_THEME_BIN = "${pkgs.nixos-theme}/bin/nixos-theme";
    NIXOS_SHELL_PATH = shellPath;
    NIXOS_WALLPAPER_DIR = writableWallpaperDir;
    NIXOS_FALLBACK_WALLPAPER_DIR = fallbackWallpaperDir;
    NIXOS_POWER_BACKEND = powerBackend;
    NIXOS_CURL_BIN = "${pkgs.curl}/bin/curl";
    NIXOS_ZENITY_BIN = "${pkgs.zenity}/bin/zenity";
    NIXOS_YDOTOOL_BIN = "${pkgs.ydotool}/bin/ydotool";
    NIXOS_BAR_TRANSPARENT =
      if hostCtx.shell.bar.transparent
      then "1"
      else "0";
    NIXOS_HYPR_BLUR =
      if hyprCfg.blur.enable
      then "1"
      else "0";
    NIXOS_HYPR_SHADOW =
      if hyprCfg.shadow.enable
      then "1"
      else "0";
    NIXOS_HYPR_ANIMATIONS =
      if hyprCfg.animations.enable
      then "1"
      else "0";
  };

  xdg.configFile."quickshell".source = shellPath;
}
