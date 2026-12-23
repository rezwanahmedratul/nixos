# Declarative-only shell configuration and removal of Settings Window

We are removing the **Desktop Shell** Settings Window, `settings.json`, and generated `hyprland-settings.lua` runtime overrides so every bar, weather, and Hyprland visual setting is strictly controlled by the **Declarative Layer** (`hosts/<host>/variables.nix` → `NIXOS_SHELL_DEFAULTS_JSON` / `NIXOS_HYPR`). `SettingsService` becomes a read-only facade over `NIXOS_SHELL_DEFAULTS_JSON`, with `oskPinned` kept purely in memory for the current session.

The **Runtime Layer** (`$XDG_STATE_HOME/nixos/`) is narrowed to live **Theme Engine** state (`state.json`, `generated/` palette outputs) and user tasks (`todo.json`), with the active wallpaper image and `mode` (dark/light) remaining mutable at runtime. `nixos.theme.scheme`, `nixos.theme.transparencyEnabled`, and `nixos.theme.transitionKind` are strictly controlled by the **Declarative Layer** (`hosts/<host>/variables.nix` → `NIXOS_SHELL_STYLE_JSON`), while `nixos.theme.mode` seeds the initial **Runtime Layer** polarity. The Control Center header drops its `settings` and redundant dark/light buttons (keeping the power button), and the Control Center grid removes its `settings`, `theme`, `themeMenu`, and `session` tiles in favor of a `Wallpaper` tile opening the standalone floating **WallhavenModal** (`wallhaven` IPC, with a `Local` switch to `WallpaperPicker`). `ThemeSection.qml` and runtime `scheme`/`transitionKind` mutators in `Theme.qml` IPC and `LauncherService.qml` are removed (while `mode` stays mutable via `Theme.toggleMode()` / `setMode` IPC and `state.json`). **Flyout Menus** drop the `tune` ("All controls") button from `FlyoutHeader.qml`.

Supersedes the `settings.json`, `hyprland-settings.lua`, and Settings Window portions of [ADR 0003](0003-declarative-runtime-boundary-and-theme-engine.md).

## Considered Options

- **Keep `settings.json` with a "Reset to defaults" button**: Rejected because any persisted key silently shadows `variables.nix` across `nixos-rebuild` (causing disabled items like `bar.show.weather` to reappear unexpectedly).
- **Hard-gate only `bar.show.weather` while keeping the Settings Window**: Rejected in favor of a single, unambiguous rule — no mutable `settings.json` overrides anywhere.
