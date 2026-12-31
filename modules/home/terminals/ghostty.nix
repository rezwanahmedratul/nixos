{
  config,
  self,
  ...
}: let
  termCfg = config.desktop.host.terminal;
  enabled = termCfg.ghostty.enable || termCfg.default == "ghostty";
  ghosttyColors = self.lib.state.generatedPath config.xdg.stateHome "ghostty";
in {
  programs.ghostty = {
    enable = enabled;
    enableZshIntegration = true;
    settings = {
      config-file = "?${ghosttyColors}";
      font-family = "JetBrainsMono Nerd Font";
      font-size = 11;
      background-opacity = termCfg.opacity;
      confirm-close-surface = false;
      window-padding-x = 8;
      window-padding-y = 8;
      scrollback-limit = 10000000;
      window-decoration = false;
      cursor-style-blink = false;
      resize-overlay = "never";
      gtk-single-instance = true;
    };
  };
}
