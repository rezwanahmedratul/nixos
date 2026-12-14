{
  config,
  pkgs,
  self,
  ...
}: let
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
        icon_theme = "Papirus-Dark";
        standard_dialogs = "xdgdesktopportal";
        style = "Fusion";
      };
      Fonts = {
        fixed = ''"JetBrainsMono Nerd Font,11"'';
        general = ''"RedHatDisplay,11"'';
      };
    };
  };
}
