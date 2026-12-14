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

  # Absolute Runtime Layer path derived from a Home Manager xdg.stateHome value.
  generatedPath = stateHome: file: "${stateHome}/nixos-rice/generated/${file}";
}
