{
  config,
  inputs,
  self,
  ...
}: let
  zenColors = self.lib.state.generatedPath config.xdg.stateHome "zen-colors.css";
  # zen-colors.css exposes --nixos-* tokens on :root and scopes chrome-only
  # variables under @-moz-document url-prefix("chrome://"), url-prefix("about:").
  chromeCss = ''
    @import url("file://${zenColors}");
  '';
  contentCss = ''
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
        "gfx.webrender.all" = true;
        "general.smoothScroll" = true;
        "widget.use-xdg-desktop-portal.file-picker" = 1;
        "browser.tabs.unloadOnLowMemory" = true;
        "browser.cache.memory.capacity" = 131072; # 128 MiB cap
        "browser.sessionhistory.max_total_viewers" = 2;
      };
      userChrome = chromeCss;
      userContent = contentCss;
    };
  };
}
