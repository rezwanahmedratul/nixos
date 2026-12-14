{
  osConfig ? null,
  pkgs,
  ...
}: let
  hasOsTheme = osConfig != null && osConfig ? nixos && osConfig.nixos ? theme;
  wallpaperDir =
    if hasOsTheme
    then toString osConfig.nixos.theme.wallpaperDir
    else toString ../../../assets/wallpapers;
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
  };

  xdg.configFile."quickshell".source = shellPath;
}
