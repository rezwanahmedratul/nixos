{lib}: let
  targets = [
    {
      key = "colors_json";
      template = "colors.json.tpl";
      output = "colors.json";
    }
    {
      key = "hyprland_colors";
      template = "hyprland-colors.lua.tpl";
      output = "hyprland-colors.lua";
    }
    {
      key = "alacritty";
      template = "alacritty.toml.tpl";
      output = "alacritty.toml";
    }
    {
      key = "kitty";
      template = "kitty.conf.tpl";
      output = "kitty.conf";
    }
    {
      key = "ghostty";
      template = "ghostty.tpl";
      output = "ghostty";
    }
    {
      key = "osc_colors";
      template = "osc-colors.sh.tpl";
      output = "osc-colors.sh";
    }
    {
      key = "tmux_colors";
      template = "tmux-colors.conf.tpl";
      output = "tmux-colors.conf";
    }
    {
      key = "nixvim_colors";
      template = "nixvim-colors.lua.tpl";
      output = "nixvim-colors.lua";
    }
    {
      key = "gtk3_colors";
      template = "gtk-colors.css.tpl";
      output = "gtk3-colors.css";
    }
    {
      key = "gtk4_colors";
      template = "gtk-colors.css.tpl";
      output = "gtk4-colors.css";
    }
    {
      key = "qt6ct_colors";
      template = "qt6ct-colors.conf.tpl";
      output = "qt6ct-colors.conf";
    }
    {
      key = "zen_colors";
      template = "zen-colors.css.tpl";
      output = "zen-colors.css";
    }
    {
      key = "vtrgb";
      template = "vtrgb.tpl";
      output = "vtrgb";
    }
  ];

  generatedTargets = map (t: t.output) targets;

  matugenConfigText = templateDir:
    "[config]\n\n"
    + lib.concatMapStringsSep "\n" (t: ''
      [templates.${t.key}]
      input_path = "${templateDir}/${t.template}"
      output_path = "/${t.output}"
    '')
    targets;
in {
  inherit targets generatedTargets matugenConfigText;

  # Shell-expandable Runtime Layer root directory per ADR 0003.
  rootExpr = "\${XDG_STATE_HOME:-$HOME/.local/state}/nixos";

  subdirs = {
    generated = "generated";
    cleanupLogs = "cleanup-logs";
    wallpapers = "wallpapers";
  };

  files = {
    stateJson = "state.json";
    settingsJson = "settings.json";
    todoJson = "todo.json";
    currentWallpaper = "current-wallpaper";
    hyprlandSettingsLua = "hyprland-settings.lua";
  };

  # Absolute Runtime Layer path derived from a Home Manager xdg.stateHome value.
  generatedPath = stateHome: file:
    assert lib.assertMsg (builtins.elem file generatedTargets || file == "hyprland-settings.lua")
    "lib.state.generatedPath: unknown Runtime Layer target '${file}'"; "${stateHome}/nixos/generated/${file}";
}
