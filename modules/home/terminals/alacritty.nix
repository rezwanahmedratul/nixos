{
  config,
  lib,
  self,
  ...
}: let
  termCfg = config.desktop.host.terminal;
  enabled = termCfg.alacritty.enable || termCfg.default == "alacritty";
  fontFamily = "JetBrainsMono Nerd Font";
  alacrittyColors = self.lib.state.generatedPath config.xdg.stateHome "alacritty.toml";
in {
  programs.alacritty = {
    enable = enabled;
    settings = lib.mkDefault {
      general = {
        import = [alacrittyColors];
        live_config_reload = true;
      };
      window = {
        opacity = termCfg.opacity;
        dynamic_padding = true;
        padding = {
          x = 8;
          y = 8;
        };
      };
      scrolling.history = 10000;
      font = {
        normal = {
          family = fontFamily;
          style = "Regular";
        };
        bold = {
          family = fontFamily;
          style = "Bold";
        };
        italic = {
          family = fontFamily;
          style = "Italic";
        };
        bold_italic = {
          family = fontFamily;
          style = "Bold Italic";
        };
        size = 11;
      };
    };
  };
}
