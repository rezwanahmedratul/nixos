{
  config,
  self,
  ...
}: let
  btopTheme = self.lib.state.generatedPath config.xdg.stateHome "btop.theme";
in {
  # Runtime Layer symlink so wallpaper switches re-theme btop without rebuilding.
  xdg.configFile."btop/themes/matugen.theme".source =
    config.lib.file.mkOutOfStoreSymlink btopTheme;

  programs = {
    btop = {
      enable = true;
      settings = {
        color_theme = "matugen";
        vim_keys = true;
        rounded_corners = true;
        theme_background = false;
        proc_tree = true;
        show_uptime = true;
        show_coretemp = true;
        cpu_sensor = "auto";
        show_disks = true;
        only_physical = true;
      };
    };

    htop.enable = true;
  };
}
