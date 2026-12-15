{lib}: {
  # Shell-expandable Runtime Layer root directory per ADR 0003.
  rootExpr = "\${XDG_STATE_HOME:-$HOME/.local/state}/nixos-rice";

  subdirs = {
    generated = "generated";
  };

  files = {
    stateJson = "state.json";
    currentWallpaper = "current-wallpaper";
  };

  # Single source of truth for Theme Engine generated Runtime Layer files.
  generatedTargets = [
    "colors.json"
    "hyprland-colors.lua"
    "alacritty.toml"
    "kitty.conf"
    "ghostty"
    "osc-colors.sh"
    "tmux-colors.conf"
    "nixvim-colors.lua"
    "gtk3-colors.css"
    "gtk4-colors.css"
    "qt6ct-colors.conf"
    "zen-colors.css"
  ];

  # Absolute Runtime Layer path derived from a Home Manager xdg.stateHome value.
  generatedPath = stateHome: file: "${stateHome}/nixos-rice/generated/${file}";
}
