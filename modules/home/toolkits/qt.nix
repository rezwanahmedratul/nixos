{
  config,
  pkgs,
  self,
  ...
}: let
  mode = config.desktop.host.theme.mode;
  dsFont = config.desktop.host.desktopShell.font;
  qt6ctColors = self.lib.state.generatedPath config.xdg.stateHome "qt6ct-colors.conf";
in {
  qt = {
    enable = true;
    platformTheme = {
      name = "qt6ct";
      package = pkgs.qt6Packages.qt6ct;
    };
    qt6ctSettings = {
      Appearance = {
        color_scheme_path = qt6ctColors;
        custom_palette = true;
        icon_theme =
          if mode == "light"
          then "Papirus-Light"
          else "Papirus-Dark";
        standard_dialogs = "xdgdesktopportal";
        style = "Fusion";
      };
      Fonts = {
        fixed = "JetBrainsMono Nerd Font,11";
        general = "${dsFont},10";
      };
    };
  };
}
