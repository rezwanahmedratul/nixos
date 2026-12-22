# Declarative top bar config, filled icons, iOS battery, and notification flyout

Superseding the icon-weight, Todo-icon, single-workspace-style, and clock-menu notification choices of [ADR-0008](0008-modular-flyout-menus-and-minimal-bar.md), the **Desktop Shell** top bar now uses minimal filled iconography, a custom horizontal iOS-style battery pill, a NixOS launcher button, selectable workspace styles, a dedicated notifications flyout, and declarative per-host defaults in `topbar.nix`.

## Context

The previous thin unfilled (`weight: 300, fill: 0`) `Material Symbols Rounded` glyphs looked faint over busy wallpapers, the speaker glyph sat slightly low optically, the vertical battery icon with separate `%` text used unnecessary width, notifications were buried inside `ClockMenu`, Todo added clutter to the bar, and bar composition was hardcoded in `TopBar.qml`.

## Decision

1. **Declarative defaults with live overrides (`hosts/<host>/topbar.nix`)**:
   - Mirror `variables.nix` with a dedicated `topbar.nix` (`hosts/default/topbar.nix` and `hosts/firefly/topbar.nix`) feeding `options.nixos.bar` (`modules/core/options.nix`) → `NIXOS_BAR_*` environment variables (`modules/home/host-context.nix`).
   - `SettingsService.qml` loads those env vars as immutable defaults and allows live overrides via `settings.json` from the redesigned **Top Bar** page in `SettingsWindow.qml` (with a **Reset to defaults** button to snap back to `topbar.nix`).
2. **Filled minimal iconography & alignment**:
   - Right-side bar buttons switch to `Material Symbols Rounded` with `fill: 1`, `weight: Font.Normal` (`400`).
   - Audio speaker icon applies a `-1px` optical vertical offset to align visually with Wi-Fi, Bluetooth, bell, and battery.
   - A subtle vertical divider separates active system tray icons from core status icons.
3. **Custom iOS-style horizontal battery pill**:
   - Replaces both `battery_5_bar` and the separate `%` label with a `28×15px` capsule + `2px` terminal nub, proportional inner fill (green when charging, red when ≤ 20% discharging), and two-layer clipped centered percentage text for high contrast across the fill boundary.
4. **NixOS launcher button**:
   - Left of the workspace cluster, a `\uf313` NixOS glyph (`JetBrainsMono Nerd Font`) toggles the app launcher on left-click.
5. **Selectable workspace styles (`"dots"` | `"omanix"`)**:
   - Preserves the existing `"dots"` style (focused number + subtle dots) and adds `"omanix"` (workspace numbers `1–5`+, occupied/focused full opacity, empty dimmed, focused workspace rendered as `\uf14fb` dot glyph in `Theme.primary`).
   - Defaults to `"omanix"` in `topbar.nix` and is switchable both declaratively and live in `SettingsWindow.qml`.
6. **Dedicated Notifications flyout & Todo bar removal**:
   - Removes the `notifications` tab and extra DND button from `ClockMenu.qml` (leaving Calendar and Timer).
   - Adds a dedicated `NotificationsMenu.qml` flyout anchored top-right (with DND toggle and `NotificationsSection`), detaching `ShellState.notificationsOpen` from `ControlCenter.qml`.
   - Adds a bell icon on the right side of the top bar with an unread dot and middle-click DND toggle.
   - Defaults `show.todo = false` in `topbar.nix` while keeping `TodoSection` inside `ControlCenter` and the `todoMenu` IPC intact.

## Considered Options

- **Keep bar composition strictly declarative (no live Settings toggles)**: Rejected so users can test layout changes immediately before committing them to `hosts/<host>/topbar.nix`.
- **Inline bar settings inside `variables.nix`**: Rejected in favor of a dedicated `topbar.nix` file to keep system/host variables concise and separate from **Desktop Shell** layout defaults.
- **Remove `dots` workspace style or `TodoMenu` completely**: Rejected to keep both styles selectable and preserve `TodoSection` in Control Center and IPC compatibility.
