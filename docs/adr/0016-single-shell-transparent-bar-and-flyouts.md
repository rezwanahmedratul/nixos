# Single-style transparent top bar, Status Group trigger, and redesigned Flyout Menus

Supersedes [ADR-0015](0015-declarative-lucid-style-layer.md) and amends [ADR-0008](0008-modular-flyout-menus-and-minimal-bar.md) and [ADR-0009](0009-declarative-topbar-and-filled-icons.md) once the corresponding refactor lands.

We are collapsing the dual-style (`clean` / `lucid`) **Desktop Shell** into a single declarative `desktopShell` configuration in `hosts/<host>/variables.nix` (still hard-gated from `settings.json`). Maintaining two parallel aesthetics, three bar shapes, four workspace styles, and 13 wallpaper widgets added branching complexity across Nix, QML, and checks for options that are never switched.

## Decision

- **Single `desktopShell` namespace**: Replace `shellStyle` and `lucid.*` with a single `desktopShell` block keeping only the options we actually customize: `font`, `bar` (`topMargin`, `sideMargin`, `spacing`, `contentScale`, `popupGap`, `joinedGroups`, `styles.{clock,tray,notifications}`), `controlCenter` (`layout`, `cardBehindBlocks`, `styles.*`), `launcher` (`modes`, `width`, `density`, `searchPosition`, `modeBar`), and `notifications` (`showIcons`, `progress`, `inlineReply`). Bake in `firefly`'s current aesthetic defaults (`jellyMotion = true`, `expressiveShapes = true`, `glassEnable = false`, `glassOpacity = 0.78`, `overviewAndSession = true`, top bar position, `omanix` workspaces, `pill` OSD, `dock` session, grouped notifications).
- **Transparent, pill-less, divider-less top bar with no hover effects**: Drop bar background fills, bottom hairline borders, pill/island/notch containers, inter-section dividers, and hover expansion/highlights (keeping `Qt.PointingHandCursor` only). Use `WallpaperSampler` per-zone adaptive luminance ink for contrast over the active wallpaper, with `Theme.primary` reserved for the focused workspace glyph.
- **Center weather readout**: Place a compact filled weather icon + short temperature (e.g. `4°`, without `C`/`F` or city name) beside the clock when `topbar.nix` sets `show.weather = true`, hidden until `WeatherService.hasData` is true. Left-click opens `WeatherPopup`; right/middle-click refreshes. The notification bell remains on the right side.
- **Status Group replaces the Control Center gear icon**: Remove `show.controlCenter` and the gear button from the top bar. Group `wifi`, `bluetooth`, `audio`, and `battery` with tight fixed spacing via `joinedGroups` (no container box or dividers). Left-clicking an item opens its dedicated **Flyout Menu**; right-clicking any item in the **Status Group** (or clicking the header "All controls" button inside any **Flyout Menu**, or using keybind/IPC) opens the Control Center.
- **Unified, icon-anchored Flyout Menus**: Anchor single-purpose **Flyout Menus** (`WifiMenu`, `BluetoothMenu`, `AudioMenu`, `PowerMenu`, `WeatherPopup`, `ClockMenu`, `NotificationsMenu`, `TodoMenu`) centered horizontally beneath their clicked top-bar item (clamped to screen bounds with `sideMargin`), while keeping `ControlCenter` right-aligned. Redesign `WifiMenu`, `BluetoothMenu`, `AudioMenu`, `PowerMenu`, and `WeatherPopup` on a shared tonal Material 3 Expressive card language using Control Center style tokens (`styles.sliders`, `styles.tiles`, `primaryContainer` active state), and align `NotificationsMenu`, `ClockMenu`, and `TodoMenu` visually without changing behavior.

## Considered Options

- **Keeping `shellStyle = "clean" | "lucid"` as a rollback switch**: Dropped because the single transparent style is now the baseline and maintaining dual QML branches doubled review and test surface.
- **Keeping the 13 Desktop Widgets**: Dropped to keep the **Desktop Shell** focused on the bar, popups, launcher, Control Center, notifications, OSD, and session surfaces; `nixos-widgets-blur` is removed with them.
- **Keeping a separate Control Center gear icon or having left-click on the Status Group open Control Center**: Dropped because left-clicking individual items for dedicated **Flyout Menus** is faster for single-purpose actions, while right-clicking the **Status Group**, the in-flyout jump button, and keybinds/IPC preserve one-step access to the Control Center.
- **Keeping dividers between sections or inside the Status Group**: Dropped for a cleaner transparent bar that relies purely on `spacing` vs. tighter **Status Group** spacing.
- **Keeping alternate bar shapes (`islands`, `notches`, `full` with background), workspace styles (`dots`, `shapes`, `numbers`), `notch` OSD, `grid`/`list` session layouts, and ungrouped notifications**: Deleted outright instead of hidden behind defaults so dead code does not linger.

## Consequences

- `docs/adr/0015-declarative-lucid-style-layer.md` and `docs/lucid-style.md` should be deleted once the implementation commits land (git retains history), leaving `docs/desktop-shell.md` as the current reference.
- `checks/eval/shell-style.nix` and `checks/quickshell/style-config.nix` are replaced or updated to assert the single `desktopShell` schema, absence of removed keys (`shellStyle`, `lucid`, `widgets`, `barShowControlCenter`), and hard-gating from `settings.json`.
