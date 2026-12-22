# Modular flyout menus, minimal top bar, and BlueZ enablement

Superseding the single-drawer-only and active-title/media bar choices of [ADR-0001](0001-custom-quickshell-desktop-shell.md), the **Desktop Shell** now exposes dedicated per-functionality flyout menus anchored to individual top-bar icons while retaining a slimmed-down **Control Center** hub accessible from its own right-side bar icon.

## Context

Grouping Wi-Fi, Bluetooth, audio, power, notifications, calendar, timer, and tasks solely inside one drawer added extra clicks for single-purpose actions, while active window titles, media chips, weather, and a separate power button cluttered the top bar. Cards and headers also carried redundant subtitles and helper sentences. Separately, Bluetooth failed at runtime because `hardware.bluetooth.enable` was not enabled in the **Declarative Layer**.

## Decision

1. **Dual-access menu model** (all mutually exclusive via `ShellState.activePopup`):
   - **Wi-Fi / Network**: toggle, scan, network list (with PSK entry), ethernet state, IP address, link speed, Forget, and Copy IP.
   - **Bluetooth**: toggle, discovery, device list, pair/connect/disconnect, and connected-device battery percentage.
   - **Audio**: output volume/mute, output sink selector, input/mic volume/mute, and per-app Volume Mixer.
   - **Battery / Power**: percentage, charge state, time remaining/wattage/health, Power Profile switcher, theme toggle, lazy-polled System Stats (CPU, RAM, temp, uptime — polled only while open), and four icon-only power actions (Lock, Suspend, Reboot, Shutdown).
   - **Clock / Notifications**: month Calendar, Notifications with DND toggle, and Pomodoro/Timer tab.
   - **Todo**: separate dedicated icon and flyout menu.
   - **Control Center**: retained as an icon-triggered hub on the right side of the top bar containing all components together.
2. **Minimal top bar**:
   - Left: pill-less focused workspace number in `Theme.primary` with subtle dots for unfocused workspaces. No active app title.
   - Center: clock only (no media chip).
   - Right: conditional status indicators hidden when idle (Stay Awake, DND, mic-in-use dot, active `gpu-screen-recorder` dot, active Pomodoro countdown, Caps Lock / non-primary keyboard layout), system tray, dedicated minimal `Material Symbols Rounded` (`weight: 300`, `fill: 0`) icons for Todo, Wi-Fi, Bluetooth, Audio, Battery (`%` retained), and Control Center.
   - Weather chip and dedicated Power button are removed from the top bar; `WeatherPopup`/`WeatherService` and `SessionScreen` remain available via IPC/keybinds.
3. **Minimal copy rule**: Every menu and card uses icon-first controls and compact numeric/state readouts only — no descriptive subtitles, no redundant section headers where the menu implies context, and no chatty empty-state sentences.
4. **BlueZ in the Declarative Layer**: Enable `hardware.bluetooth` (`enable = true`, `powerOnBoot = true`, `settings.General.Experimental = true` for battery reporting) in `modules/core/network.nix`. Missing adapters (such as in VMs) continue to degrade gracefully in `BluetoothService.qml`.
5. **No `hyprsunset`**: Night Light / `hyprsunset` remains excluded.

## Considered Options

- **Replace Control Center completely with flyouts**: Rejected because having a single hub icon on the right side of the bar preserves one-click access to all components together alongside fast single-purpose flyouts.
- **Delete Weather code and IPC entirely**: Rejected in favor of removing only the top-bar chip so `WeatherPopup` remains reachable via IPC/keybind.
- **Enable `hyprsunset` for Night Light**: Rejected as unnecessary for the current setup.
- **Custom vector or Nerd Font bar icons**: Rejected in favor of lighter-weight (`300`), unfilled `Material Symbols Rounded` glyphs to preserve iconography consistency from ADR-0001.
