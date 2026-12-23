# Declarative Top Bar config template — copy alongside variables.nix.
# `height`, `clock24h`, and `show.*` seed live defaults (also editable in
# Settings → Top Bar via settings.json). Geometry, grouping, and `styles.*`
# are hard-gated from settings.json (NIXOS_SHELL_BAR_*).
{
  # ── Layout & Geometry ───────────────────────────────────────────────────────
  height = 38;
  clock24h = false;
  topMargin = 0;
  sideMargin = 4;
  spacing = 3;
  contentScale = 1.0; # 0.75 – 1.5
  popupGap = 8;

  # ── Grouping & Styles (read-only at runtime) ────────────────────────────────
  joinedGroups = [
    ["wifi" "bluetooth" "brightness" "audio" "battery"]
  ];

  styles = {
    clock = "inline"; # "accent" | "inline" | "stacked"
    tray = "icons"; # "icons" | "collapsed"
    notifications = "dot"; # "dot" | "badge"
  };

  # ── Item Visibility ─────────────────────────────────────────────────────────
  show = {
    # Left
    launcher = true;
    workspaces = true;

    # Center
    clock = true;
    weather = true; # hidden until WeatherService has data

    # Right (utility & notifications)
    indicators = true;
    tray = true;
    notifications = true;
    todo = false;

    # Right (Status Group: left-click flyout, right-click Control Center)
    wifi = true;
    bluetooth = true;
    brightness = true; # hidden when BrightnessService has no backlight device
    audio = true;
    battery = true;
  };
}
