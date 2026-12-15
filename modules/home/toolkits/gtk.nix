{
  config,
  lib,
  osConfig,
  pkgs,
  self,
  ...
}: let
  mode = osConfig.nixos.theme.mode;
  gtk3Colors = self.lib.state.generatedPath config.xdg.stateHome "gtk3-colors.css";
  gtk4Colors = self.lib.state.generatedPath config.xdg.stateHome "gtk4-colors.css";
in {
  gtk = {
    enable = true;
    colorScheme = lib.mkDefault mode;

    font = {
      name = "RedHatDisplay";
      size = 11;
      package = pkgs.redhat-official-fonts;
    };

    theme = {
      name =
        if mode == "light"
        then "adw-gtk3"
        else "adw-gtk3-dark";
      package = pkgs.adw-gtk3;
    };

    iconTheme = {
      name = "Papirus-Dark";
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
