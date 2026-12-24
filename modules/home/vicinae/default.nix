{
  config,
  inputs,
  pkgs,
  self,
  ...
}: let
  vicinaeTheme = self.lib.state.generatedPath config.xdg.stateHome "vicinae.toml";
in {
  imports = [
    inputs.vicinae.homeManagerModules.default
  ];

  # Runtime Layer symlink so wallpaper switches re-theme Vicinae live without rebuilding.
  xdg.dataFile."vicinae/themes/matugen.toml".source =
    config.lib.file.mkOutOfStoreSymlink vicinaeTheme;

  programs.vicinae = {
    enable = true;
    systemd = {
      enable = true;
      autoStart = true;
      environment = {
        USE_LAYER_SHELL = 1;
      };
    };
    settings = {
      close_on_focus_loss = true;
      consider_preedit = true;
      pop_to_root_on_close = true;
      favicon_service = "twenty";
      search_files_in_root = true;
      font = {
        normal = {
          size = 12;
          family = "JetBrainsMono Nerd Font";
        };
      };
      theme = {
        light = {
          name = "matugen";
          icon_theme = "default";
        };
        dark = {
          name = "matugen";
          icon_theme = "default";
        };
      };
      launcher_window = {
        opacity = 0.98;
      };
    };
    extensions = with inputs.vicinae-extensions.packages.${pkgs.stdenv.hostPlatform.system}; [
      nix
      power-profile
      hypr-keybinds
      process-manager
    ];
  };
}
