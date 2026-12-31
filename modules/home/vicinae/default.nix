{
  config,
  inputs,
  lib,
  pkgs,
  self,
  ...
}: let
  hostCtx = config.desktop.host;
  dsCfg = hostCtx.desktopShell;
  hyprCfg = hostCtx.hyprland;
  enabled = dsCfg.launcher.provider == "vicinae";
  vicinaeTheme = self.lib.state.generatedPath config.xdg.stateHome "vicinae.toml";

  # Mirror LauncherModal dimensions from pkgs/nixos-shell/src/modules/launcher/LauncherModal.qml.
  launcherWidth =
    {
      compact = 460;
      standard = 560;
      wide = 680;
    }.${
      dsCfg.launcher.width
    };
  launcherHeight =
    if dsCfg.launcher.density == "comfortable"
    then 520
    else 460;
in {
  imports = [
    inputs.vicinae.homeManagerModules.default
  ];

  # Runtime Layer symlink so wallpaper switches re-theme Vicinae live without rebuilding.
  xdg.dataFile."vicinae/themes/matugen.toml" = lib.mkIf enabled {
    source = config.lib.file.mkOutOfStoreSymlink vicinaeTheme;
  };

  programs.vicinae = {
    enable = enabled;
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
      tray = {
        enabled = false;
      };
      font = {
        rendering = "native";
        normal = {
          family = dsCfg.font;
          # 9.5pt ≈ 12.6px at 96 DPI, matching Desktop Shell body text (11–12px).
          size = 9.5;
        };
      };
      theme = {
        light = {
          name = "matugen";
          icon_theme = "auto";
        };
        dark = {
          name = "matugen";
          icon_theme = "auto";
        };
      };
      launcher_window = {
        opacity = 1.0;
        material = "none";
        rounding = hyprCfg.rounding;
        dim_background = false;
        clock = {
          enabled = false;
        };
        size = {
          width = launcherWidth;
          height = launcherHeight;
        };
        client_side_decorations = {
          enabled = true;
          border_width = hyprCfg.borderSize;
          shadow_size =
            if hyprCfg.shadow.enable
            then 12
            else 0;
        };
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
