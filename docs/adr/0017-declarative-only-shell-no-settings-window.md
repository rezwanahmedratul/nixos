# Declarative-only shell configuration and removal of Settings Window

We are removing the **Desktop Shell** Settings Window, `settings.json`, and generated `hyprland-settings.lua` runtime overrides so every bar, weather, and Hyprland visual setting is strictly controlled by the **Declarative Layer** (`hosts/<host>/variables.nix` → `NIXOS_SHELL_DEFAULTS_JSON` / `NIXOS_HYPR`). `SettingsService` becomes a read-only facade over `NIXOS_SHELL_DEFAULTS_JSON`, with `oskPinned` kept purely in memory for the current session.

The **Runtime Layer** (`$XDG_STATE_HOME/nixos/`) is narrowed to live **Theme Engine** state (`state.json`, `generated/` palette outputs) and user tasks (`todo.json`). To keep live **Theme Engine** controls reachable without a Settings Window, the Control Center header drops its `settings` and redundant dark/light buttons, and the Control Center grid replaces its `settings` and `wallpaper` tiles with a single `Theme` tile opening a compact **Theme Menu** (dark/light toggle, palette scheme, adaptive transparency, transition style, and a button to open `WallpaperPicker`).

Supersedes the `settings.json`, `hyprland-settings.lua`, and Settings Window portions of [ADR 0003](0003-declarative-runtime-boundary-and-theme-engine.md).

## Considered Options

- **Keep `settings.json` with a "Reset to defaults" button**: Rejected because any persisted key silently shadows `variables.nix` across `nixos-rebuild` (causing disabled items like `bar.show.weather` to reappear unexpectedly).
- **Hard-gate only `bar.show.weather` while keeping the Settings Window**: Rejected in favor of a single, unambiguous rule — no mutable `settings.json` overrides anywhere.
