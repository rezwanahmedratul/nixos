{
  config,
  self,
  ...
}: let
  termCfg = config.desktop.host.terminal;
  enabled = termCfg.kitty.enable || termCfg.default == "kitty";
  kittyColors = self.lib.state.generatedPath config.xdg.stateHome "kitty.conf";
in {
  programs.kitty = {
    enable = enabled;
    settings = {
      font_family = "JetBrainsMono Nerd Font";
      font_size = 11;
      allow_remote_control = "socket-only";
      scrollback_lines = 10000;
      enable_audio_bell = false;
      confirm_os_window_close = 0;
      window_padding_width = 8;
      background_opacity = toString termCfg.opacity;
    };
    shellIntegration = {
      enableZshIntegration = true;
      mode = "enabled";
    };
    extraConfig = ''
      include ${kittyColors}
    '';
  };
}
