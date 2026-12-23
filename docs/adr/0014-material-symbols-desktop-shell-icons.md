# Material Symbols Rounded for Desktop Shell icons

Superseding the Nerd Font icon choices for right-side bar buttons and Control Center in [ADR-0009](0009-declarative-topbar-and-filled-icons.md), the **Desktop Shell** (`pkgs/nixos-shell/`) now uses `Material Symbols Rounded` for all status, control, and menu iconography.

## Context

Previously, `TopBar.qml`, `QuickTogglesGrid.qml`, `WifiSection.qml`, `WifiMenu.qml`, `BluetoothMenu.qml`, and `NotificationsMenu.qml` mixed `MaterialSymbol` glyphs with `JetBrainsMono Nerd Font` PUA glyphs via a `nerdIcon` toggle on `BarIconBtn.qml` and `QuickTile.qml` and `wifiNerdGlyph` / `networkNerdGlyph` helpers. This produced inconsistent stroke weights, optical padding, and styling across the **Desktop Shell** and prevented dynamic Material You variable-font `FILL` transitions.

## Decision

1. **Desktop Shell only**:
   - Migrate all status, toggle, and menu icons inside `pkgs/nixos-shell/` to `Material Symbols Rounded` (`pkgs.material-symbols`, `[FILL,GRAD,opsz,wght]`).
   - Keep `JetBrainsMono Nerd Font` untouched for terminal and CLI tools (Alacritty, Kitty, Ghostty, `lazygit`, `nixvim`, `p10k`).
2. **Two explicit Nerd Font exceptions preserved**:
   - The NixOS launcher glyph (`\uf313`) in `TopBar.qml` stays as a brand-mark exception because Material Symbols has no NixOS logo.
   - The `omanix` focused workspace dot glyph (`\uDB85\uDCFB`) in `WorkspaceStrip.qml` stays as-is.
3. **Fill, weight, and optical sizing**:
   - Top bar right-side icons use `fill: 1`, `weight: Font.Normal` (`400`), and `iconPixelSize: 17` to match the visual weight of the battery pill and clock.
   - Control Center quick tiles and flyout menu icons use `MaterialSymbol` with dynamic `fill: 0 → 1` on active/connected states.
   - The redundant DND indicator icon in `TopBar.qml` is shown only when the right-side notifications bell is hidden (`!SettingsService.barShowNotifications`).
4. **Canonical glyph mapping & API cleanup**:
   - Remove the `nerdIcon` branch from `BarIconBtn.qml` and `QuickTile.qml`, and replace `wifiNerdGlyph` / `networkNerdGlyph` with `wifiIcon` / `networkIcon` in `NetworkHelpers.js` and `NetworkService.qml`.
   - **Notifications**: `notifications` / `notifications_off`
   - **Network**: `lan` (ethernet), `signal_wifi_off` (disconnected/off), and 5 signal levels (`signal_wifi_0_bar`, `network_wifi_1_bar`, `network_wifi_2_bar`, `network_wifi_3_bar`, `signal_wifi_4_bar`)
   - **Wi-Fi security**: `lock`
   - **Bluetooth**: `bluetooth_disabled`, `bluetooth`, `bluetooth_connected`
   - **Audio**: `volume_off`, `headphones`, `volume_mute` (1–33%), `volume_down` (34–66%), `volume_up` (67–100%)
   - **Control Center / Settings**: `settings`

## Considered Options

- **Replace the NixOS launcher glyph with a Material Symbol (`apps` / `deployed_code`) or inline SVG**: Rejected to preserve the existing NixOS snowflake brand mark without extra asset maintenance.
- **Migrate terminal/CLI apps away from Nerd Font**: Rejected because terminal devicons and git symbols expect single-codepoint Nerd Font glyphs rather than Material Symbols ligatures.
- **Use `Material Symbols Outlined` or `Sharp`**: Rejected because `Material Symbols Rounded` matches the shell's rounded corners and existing icons.
