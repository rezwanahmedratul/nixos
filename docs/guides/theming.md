# Theming Guide

This configuration uses a live **Theme Engine** (`nixos-theme`, powered by `matugen`) to extract a Material You color palette from your active wallpaper and apply it across your desktop without rebuilding NixOS.

---

## 1. How It Works (Declarative vs. Runtime Layer)

- **Declarative Layer** (in the Nix store): Defines templates, packages, fonts, and your initial seed values (`theme.mode`, `theme.scheme`, default wallpaper).
- **Runtime Layer** (under `$XDG_STATE_HOME/nixos/`, usually `~/.local/state/nixos/`): Holds the active wallpaper symlink, `state.json`, and generated color files that apps read live.

When you switch a wallpaper, `nixos-theme`:
1. Runs `matugen` on the wallpaper using your current mode (`dark`/`light`) and scheme.
2. Enriches `colors.json` with semantic success colors and alternate-polarity colors.
3. Writes every generated theme file atomically under `$XDG_STATE_HOME/nixos/`.
4. Stages the **Boot Console** `vtrgb` palette under `/var/lib/nixos-console/` (when writable).
5. Sends live-reload signals to Hyprland, terminals, Neovim, `tmux`, GTK, and Vicinae.

---

## 2. Switching Wallpapers & Colors

### From the Desktop Shell (recommended)
- **`SUPER + SHIFT + W`** — open the **Wallpaper Picker** (supports adding, deleting, and applying wallpapers from `~/nixos/wallpaper`).
- **`SUPER + CTRL + W`** — open the **Wallhaven Browser** (optional API key via `sops-nix` enables NSFW/personal filters; see [Secrets & Biometrics](secrets-and-biometrics.md)).
- **`SUPER + ALT + W`** — cycle to the next wallpaper.

### From the command line (`nixos-theme`)

```bash
# Apply a wallpaper keeping your current mode and scheme
nixos-theme ~/nixos/wallpaper/tree.png

# Explicitly pick dark or light mode
nixos-theme --mode light ~/nixos/wallpaper/tree.png

# Explicitly pick a color scheme
nixos-theme --mode dark --scheme vibrant ~/nixos/wallpaper/tree.png

# Positional form
nixos-theme ~/nixos/wallpaper/tree.png dark expressive
```

### Available Color Schemes

Set your declarative default in `hosts/<your-host>/variables.nix` under `theme.scheme`:

- `tonal-spot` *(default)*
- `vibrant`
- `expressive`
- `fidelity`
- `content`
- `neutral`
- `monochrome`
- `rainbow`
- `fruit-salad`

---

## 3. What Gets Themed Automatically

Templates live in [`pkgs/nixos-theme/templates/`](../../pkgs/nixos-theme/templates/) and cover:

| Target | Template | Live Reload |
| --- | --- | --- |
| **Desktop Shell** (`nixos-shell`) | `colors.json.tpl` | Automatic |
| **Hyprland** borders & shadows | `hyprland-colors.lua.tpl` | `hyprctl eval` |
| **Alacritty** | `alacritty.toml.tpl` | File reload |
| **Kitty** | `kitty.conf.tpl` | `SIGUSR1` |
| **Ghostty** | `ghostty.tpl` | `SIGUSR2` |
| **tmux** | `tmux-colors.conf.tpl` | `tmux source-file` |
| **Neovim (`nixvim`)** | `nixvim-colors.lua.tpl` | `SIGUSR1` |
| **GTK 3 / GTK 4 / libadwaita** | `gtk-colors.css.tpl` | `gsettings` / `dconf` |
| **Qt6 (`qt6ct`)** | `qt6ct-colors.conf.tpl` | On app restart |
| **Zen Browser** | `zen-colors.css.tpl` | On browser reload/restart |
| **Vicinae launcher** | `vicinae.toml.tpl` | `vicinae theme set matugen` |
| **Running PTY terminals** | `osc-colors.sh.tpl` | OSC escape replay |
| **Boot Console** (TTY) | `vtrgb.tpl` | Next boot / console reload |

> **Note:** VS Code and Google Antigravity intentionally keep their own editor themes.

---

## 4. Wallpaper Directory

By default, the **Desktop Shell** reads and writes wallpapers from `~/nixos/wallpaper`. Bundled wallpapers in the repo serve as a read-only fallback if that directory is missing.

To override the writable wallpaper directory for a **Host**, set `nixos.theme.writableWallpaperDir` in `hosts/<your-host>/default.nix`.

---

## 5. Login Screen & Boot Console

- **Boot Console**: Uses the generated `vtrgb` 16-color palette (no Plymouth splash). Disable with `nixos.boot.consoleTheme.enable = false;` in `hosts/<your-host>/default.nix`.
- **Login Screen**: Uses `qylock` with the theme set in `loginTheme` in `hosts/<your-host>/variables.nix`.
