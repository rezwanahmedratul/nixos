{
  config,
  lib,
  pkgs,
  self,
  ...
}: let
  mode = config.desktop.host.theme.mode;
  dsFont = config.desktop.host.desktopShell.font;
  fontPkg =
    if dsFont == "Google Sans Flex"
    then pkgs.google-sans-flex
    else pkgs.inter;
  gtk3Colors = self.lib.state.generatedPath config.xdg.stateHome "gtk3-colors.css";
  gtk4Colors = self.lib.state.generatedPath config.xdg.stateHome "gtk4-colors.css";
in {
  gtk = {
    enable = true;
    colorScheme = lib.mkDefault mode;

    font = {
      name = dsFont;
      size = 10;
      package = fontPkg;
    };

    theme = {
      name =
        if mode == "light"
        then "adw-gtk3"
        else "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };

    iconTheme = {
      name =
        if mode == "light"
        then "Papirus-Light"
        else "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };

    gtk3.extraCss = ''
      @import url("file://${gtk3Colors}");
    '';

    gtk4 = {
      theme = null;
      extraCss = ''
        @import url("file://${gtk4Colors}");
      '';
    };
  };
}
