# Desktop Shell (`desktopShell`)

> **Target Architecture** — describes the consolidated single-style **Desktop Shell** specified in [ADR-0016](adr/0016-single-shell-transparent-bar-and-flyouts.md) using terms from [GLOSSARY.md](../GLOSSARY.md). Replaces `docs/lucid-style.md` once the refactor plan in [`docs/plans/single-shell-transparent-bar.md`](plans/single-shell-transparent-bar.md) lands.

`nixos-shell` uses a single Material 3 Expressive aesthetic with live `matugen` wallpaper colors across the entire system. All `desktopShell.*` options are hard-gated by the **Declarative Layer** (`NIXOS_SHELL_*` environment variables exported by `modules/home/host-context.nix`) and excluded from `SettingsSchema.js`, so `$XDG_STATE_HOME/nixos/settings.json` cannot read, write, or shadow them.

## Configuration Split

- **`hosts/<host>/topbar.nix`** owns mutable-default bar visibility (`show.*`), `height`, and `clock24h`.
  - `show.weather = true` enables the compact center weather readout beside the clock.
  - `show.controlCenter` and `workspaceStyle` are removed (`omanix` workspaces are fixed; the **Status Group** replaces the gear icon).
- **`hosts/<host>/variables.nix`** owns the read-only `desktopShell` block:

```nix
desktopShell = {
  font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
  bar = {
    topMargin = 0;       # gap from top screen edge
    sideMargin = 4;      # left/right bar inset
    spacing = 3;         # gap between unjoined bar items
    contentScale = 1.0;  # 0.75 – 1.5
    popupGap = 8;        # gap between bar and anchored popups
    joinedGroups = [
      ["wifi" "bluetooth" "audio" "battery"]
    ];
    styles = {
      clock = "inline";      # "accent" | "inline" | "stacked"
      tray = "icons";        # "icons" | "collapsed"
      notifications = "dot"; # "dot" | "badge"
    };
  };
  controlCenter = {
    layout = "two-columns"; # "classic" | "column" | "two-columns" | "wide"
    cardBehindBlocks = true;
    styles = {
      sliders = "thin";   # "bold" | "plain" | "thin" | "wavy"
      bigTiles = "pill";  # "pill" | "shapes" | "compact" | "outline"
      tiles = "round";    # "round" | "shapes" | "icons" | "square"
      gauges = "tiles";   # "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
    };
  };
  launcher = {
    modes = true;              # >, >theme, >wallpaper, ?, $, inline calc
    width = "wide";            # "compact" | "standard" | "wide"
    density = "compact";       # "compact" | "comfortable"
    searchPosition = "bottom"; # "top" | "bottom"
    modeBar = false;
  };
  notifications = {
    showIcons = true;
    progress = false;
    inlineReply = true;
  };
};
```

## Baked-In Defaults (Not Configurable)

- Top bar placement (`top`), transparent background, zero borders/pills/dividers, and zero hover effects (`Qt.PointingHandCursor` only).
- Adaptive per-zone foreground ink via `WallpaperSampler` (`Theme.primary` on focused workspace glyph).
- `omanix` workspace strip, grouped notifications (`New` / `Earlier today` / `Earlier`), `pill` OSD, `dock` session layout.
- `jellyMotion = true`, `expressiveShapes = true`, `glassEnable = false`, `glassOpacity = 0.78`, `overviewAndSession = true`.

## Top Bar & Status Group Interactions

- **Center**: Clock followed immediately by `[filled weather icon] [temp°]` (no `C`/`F` or city name; hidden until `WeatherService.hasData` is true).
  - Left-click clock → `ClockMenu`; right-click toggles full date.
  - Left-click weather → `WeatherPopup`; right/middle-click refreshes weather data.
- **Right**: Optional active indicators, system tray, notification bell (middle-click toggles DND), optional todo icon, and the **Status Group** (`wifi`, `bluetooth`, `audio`, `battery`).
  - **Left-click** any item in the **Status Group** → opens its dedicated **Flyout Menu** anchored horizontally beneath the clicked icon (clamped within `sideMargin`).
  - **Right-click** any item in the **Status Group** (or click the "All controls" header button in any **Flyout Menu**, or use keybind/IPC) → opens the right-aligned Control Center.
  - Middle-click audio toggles mute; scroll audio adjusts volume; scroll workspaces cycles workspaces.

## Flyout Menus

All single-purpose **Flyout Menus** (`WifiMenu`, `BluetoothMenu`, `AudioMenu`, `PowerMenu`, `WeatherPopup`, `ClockMenu`, `NotificationsMenu`, `TodoMenu`) share `FlyoutMenu.qml` with dynamic icon-anchored horizontal positioning and a tonal Material 3 Expressive header card containing an "All controls" jump button to Control Center.

- **`WifiMenu`**: hero header with inline toggle/scan/password reveal, telemetry card, band controls, credentials prompt, tonal rows with `primaryContainer` active state, signal/lock/forget actions.
- **`BluetoothMenu`**: adapter toggle/discovery, **Connected / Paired / Available** sections, device-class icons (`headphones`, `keyboard`, `mouse`, `smartphone`, etc.), battery badges, disconnect/forget buttons.
- **`AudioMenu`**: `ExpressiveSlider` styled via `controlCenter.styles.sliders`, output/input device picker cards, compact per-app mixer cards.
- **`PowerMenu`**: charge progress bar + health/wattage/time chips, power profile pills, system stats strip, lock/suspend/reboot/poweroff icon row.
- **`WeatherPopup`**: migrated onto `FlyoutMenu`, keeps current condition hero, 2×2 metrics grid, and sunrise/sunset footer.
- **`NotificationsMenu`**, **`ClockMenu`**, **`TodoMenu`**: aligned header and tonal card chrome with existing behavior preserved.

## Explicitly Excluded

- Dual `clean`/`lucid` styles, **Desktop Widgets** (all 13 types), `BarFlare` notched/island chrome, bar hover expansion/animations, bar dividers, bottom bar placement, `dots`/`shapes`/`numbers` workspace styles, `notch` OSD, `grid`/`list` session layouts, ungrouped notifications, fixed palettes (`matugen`-only), `qt6.qtmultimedia`, live video wallpapers, Desktop icons, interactive Edit mode, drag-and-drop Control Center editor, synthesized sounds, and replacing `qylock`.
