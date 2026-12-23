# Declarative Top Bar defaults — mirrored in hosts/default/topbar.nix.
# Values here seed the Desktop Shell as immutable defaults (NIXOS_BAR_* env vars).
# Changes can also be tested live in Settings → Top Bar (saved to settings.json);
# use "Reset to defaults" there to snap back to this file.
{
  height = 38;
  clock24h = false;

  # Top bar item visibility defaults
  show = {
    launcher = true;
    workspaces = true;
    clock = true;
    weather = true;
    indicators = true;
    tray = true;
    notifications = true;
    todo = false;
    wifi = true;
    bluetooth = true;
    audio = true;
    battery = true;
  };
}
