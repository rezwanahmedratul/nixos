{
  config,
  inputs,
  self,
  ...
}: let
  zenColors = self.lib.state.generatedPath config.xdg.stateHome "zen-colors.css";
  importCss = ''
    @import url("file://${zenColors}");
  '';
in {
  imports = [inputs.custom-packages.homeModules.zen-browser];

  programs.zen-browser = {
    enable = true;
    setAsDefaultBrowser = true;

    profiles.default = {
      isDefault = true;
      settings = {
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      };
      userChrome = importCss;
      userContent = importCss;
    };
  };
}
