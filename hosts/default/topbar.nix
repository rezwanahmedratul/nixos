# Declarative Top Bar defaults template — mirrored in hosts/default/topbar.nix.
# Values here seed the Desktop Shell as immutable defaults (NIXOS_BAR_* env vars).
# Changes can also be tested live in Settings → Top Bar (saved to settings.json);
# use "Reset to defaults" there to snap back to this file.
{
  # ── Layout & Clock ──────────────────────────────────────────────────────────
  height = 38;
  clock24h = false;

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
    audio = true;
    battery = true;
  };
}
