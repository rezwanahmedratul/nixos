# Desktop Shell (`desktopShell`)

`nixos-shell` uses a single Material 3 Expressive aesthetic with live `matugen` wallpaper colors across the entire system. All `desktopShell.*` options are hard-gated by the **Declarative Layer** (`NIXOS_SHELL_*` environment variables exported by `modules/home/host-context.nix`) and excluded from `SettingsSchema.js`, so `$XDG_STATE_HOME/nixos/settings.json` cannot read, write, or shadow them.

## Configuration Split

- **`hosts/<host>/variables.nix` (`bar`)** owns all top bar config: mutable-default `height`, `clock24h`, and `show.*` (default `show.weather = true` in `modules/core/options.nix`; individual **Hosts** such as `zbook` may set it to `false`), plus hard-gated `topMargin`, `sideMargin`, `spacing`, `contentScale`, `popupGap`, `joinedGroups`, and `styles.{clock,tray,notifications}`.
- **`hosts/<host>/variables.nix`** owns the read-only `desktopShell` block (`font`, `controlCenter`, `launcher`, `notifications`):

```nix
desktopShell = {
  font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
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
    provider = "quickshell";   # "quickshell" | "vicinae"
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

- **Left**: Launcher button (right-click toggles Control Center) and workspace strip (right-click toggles Overview; scroll cycles workspaces).
- **Center**:
  - **Clock Actions** (`bar.show.clockActions`, left of clock): hover-reveal quick-action icons (screenshot, OCR, screen recording, WARP VPN, **Lid Guard**); active states stay subtly visible.
  - **Clock**: left-click → `ClockMenu`; right-click → Control Center; middle-click → toggle full date.
  - **Weather**: `[filled weather icon] [temp°]` (no `C`/`F` or city name; hidden until `WeatherService.hasData` is true). Left-click → `WeatherPopup`; right/middle-click refreshes weather data.
  - **Updates Menu** (`bar.show.updates`, right of clock): swaps to the `system_update_alt` icon without a numeric badge when flake updates exist; hover-reveal when current. Right/middle-click refreshes update status.
- **Right**: Optional active indicators, system tray, notification bell (middle-click toggles DND), optional todo icon, and the **Status Group** (`wifi`, `bluetooth`, `brightness`, `audio`, `battery`).
  - **Left-click** any item in the **Status Group** → opens its dedicated **Flyout Menu** anchored horizontally beneath the clicked icon (clamped within `sideMargin`).
  - **Right-click** any item in the **Status Group** → contextual quick-toggle: Wi-Fi toggle, Bluetooth adapter toggle, audio mute/unmute, battery **Stay Awake** toggle, or right-aligned Control Center for brightness.
  - **Middle-click** audio toggles mute; middle-click battery toggles **Stay Awake**; scroll audio adjusts volume.
  - **Control Center** opens via keybind/IPC, right-clicking the Launcher, Clock, or Brightness icon, or the header button inside **Flyout Menus**.

## Flyout Menus

All single-purpose **Flyout Menus** (`WifiMenu`, `BluetoothMenu`, `AudioMenu`, `PowerMenu`, `WeatherPopup`, `ClockMenu`, `NotificationsMenu`, `TodoMenu`) share `FlyoutMenu.qml` with dynamic icon-anchored horizontal positioning and a tonal Material 3 Expressive header card (`FlyoutHeader.qml`) containing only each menu's own functional controls (no Control Center, Settings, or theme buttons).

- **`WifiMenu`**: hero header with inline toggle/scan/password reveal, telemetry card, band controls, credentials prompt, tonal rows with `primaryContainer` active state, signal/lock/forget actions.
- **`BluetoothMenu`**: adapter toggle/discovery, **Connected / Paired / Available** sections, device-class icons (`headphones`, `keyboard`, `mouse`, `smartphone`, etc.), battery badges, disconnect/forget buttons.
- **`AudioMenu`**: `ExpressiveSlider` styled via `controlCenter.styles.sliders`, output/input device picker cards, compact per-app mixer cards.
- **`PowerMenu`**: charge progress bar + health/wattage/time chips, power profile pills, system stats strip, lock/suspend/reboot/poweroff icon row.
- **`WeatherPopup`**: migrated onto `FlyoutMenu`, keeps current condition hero, 2×2 metrics grid, and sunrise/sunset footer.
- **`NotificationsMenu`**, **`ClockMenu`**, **`TodoMenu`**: aligned header and tonal card chrome with existing behavior preserved.

## Explicitly Excluded

- Dual `clean`/`lucid` styles, **Desktop Widgets** (all 13 types), `BarFlare` notched/island chrome, bar hover expansion/animations, bar dividers, bottom bar placement, `dots`/`shapes`/`numbers` workspace styles, `notch` OSD, `grid`/`list` session layouts, ungrouped notifications, fixed palettes (`matugen`-only), `qt6.qtmultimedia`, live video wallpapers, Desktop icons, interactive Edit mode, drag-and-drop Control Center editor, synthesized sounds, and replacing `qylock`.
