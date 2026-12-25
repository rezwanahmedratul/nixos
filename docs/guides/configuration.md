# Configuration Guide

Almost everything you will want to customize lives in one file per **Host**:

```text
hosts/<your-host>/variables.nix
```

For deeper NixOS module overrides (such as custom kernel options, PRIME bus IDs, or extra `environment.systemPackages`), use:

```text
hosts/<your-host>/default.nix
```

After making changes, apply them with:

```bash
nixcli rebuild
```

> **Declarative vs. Runtime Layer**: Settings in `variables.nix` belong to the **Declarative Layer** (applied when you rebuild NixOS). Your active wallpaper and light/dark mode belong to the **Runtime Layer** (stored under `$XDG_STATE_HOME/nixos/` so they change live without rebuilding).

---

## 1. `variables.nix` Reference

### Identity & Locale

| Option | Type / Values | Description |
| --- | --- | --- |
| `host` | string | Hostname (should match `hosts/<host>/`). |
| `user` | string | Primary normal user account name. |
| `userFullName` | string or `null` | Full display name shown on the **Login Screen** and **Lockscreen**. |
| `timeZone` | string | IANA timezone, e.g. `"UTC"`, `"America/New_York"`, `"Asia/Dhaka"`. |
| `consoleKeyMap` | string | Virtual console keymap, e.g. `"us"`. |
| `gitUsername` | string or `null` | Git `user.name` managed by Home Manager (`null` skips). |
| `gitEmail` | string or `null` | Git `user.email` managed by Home Manager (`null` skips). |

### System Defaults

| Option | Values | Description |
| --- | --- | --- |
| `powerBackend` | `"ppd"` \| `"tlp"` \| `"auto-cpufreq"` \| `"none"` | Power manager. Use `"ppd"` (`power-profiles-daemon`) to switch profiles from the **Desktop Shell**. |
| `defaultTerminal` | `"alacritty"` \| `"kitty"` \| `"ghostty"` | Default terminal launched by `SUPER + RETURN` and terminal apps. |
| `fingerprintEnable` | bool | Enable `fprintd` and split fingerprint PAM unlock (see [Secrets & Biometrics](secrets-and-biometrics.md)). |
| `fprintTuiEnable` | bool | Install `fprint-tui` (requires `fingerprintEnable = true`). |
| `faceAuthEnable` | bool | Enable Howdy IR facial auth (see [Secrets & Biometrics](secrets-and-biometrics.md)). |
| `faceAuthDevicePath` | string | Stable `/dev/v4l/by-path/...` path to your IR camera. |
| `faceAuthSudoPolkitEnable` | bool | Use Howdy on `sudo` and `polkit-1`. |
| `githubAccessTokenEnable` | bool | Load a `sops-nix` GitHub PAT for Nix (requires `.sops.yaml`, age key, and `secrets/secrets.yaml`). |
| `wallhavenApiKeyEnable` | bool | Load a `sops-nix` Wallhaven API key for the Wallhaven browser. |
| `idleEnable` | bool | Enable automatic idle dimming, locking, display blanking, and suspend. |
| `loginEnable` | bool | Enable the `qylock` SDDM Wayland **Login Screen**. |
| `loginTheme` | string | Any theme directory name under `qylock`'s `themes/` (e.g. `"material-you-dark"`, `"sword"`). |
| `loginThemeOptions` | attrset | Optional per-theme configuration tweaks for `qylock`. |

### Top Bar (`bar.*`)

The top bar is strictly declarative (transparent, top edge, adaptive foreground ink).

| Option | Values / Range | Description |
| --- | --- | --- |
| `bar.height` | `22`–`56` | Top bar height in logical pixels. |
| `bar.clock24h` | bool | Default to 24-hour clock format. |
| `bar.topMargin` | int | Outer top margin in logical pixels. |
| `bar.sideMargin` | int | Left and right outer margin in logical pixels. |
| `bar.spacing` | int | Gap in logical pixels between unjoined bar items. |
| `bar.contentScale` | `0.75`–`1.5` | Scale multiplier for bar item contents. |
| `bar.popupGap` | int | Gap between the bar and anchored **Flyout Menus**. |
| `bar.joinedGroups` | list of lists | Groups of item names rendered tightly together as a **Status Group** (default: `[["wifi" "bluetooth" "brightness" "audio" "battery"]]`). |
| `bar.styles.clock` | `"accent"` \| `"inline"` \| `"stacked"` | Clock visual style. |
| `bar.styles.tray` | `"icons"` \| `"collapsed"` | System tray presentation. |
| `bar.styles.notifications` | `"dot"` \| `"badge"` | Notification bell indicator style. |
| `bar.show.*` | bool | Toggle individual items: `launcher`, `workspaces`, `clock`, `weather`, `indicators`, `tray`, `notifications`, `todo`, `wifi`, `bluetooth`, `brightness`, `audio`, `battery`. |

### Weather (`weather.*`)

| Option | Type | Description |
| --- | --- | --- |
| `weather.city` | string | City query (empty string `""` uses IP geolocation). |
| `weather.fahrenheit` | bool | Use °F instead of °C. |
| `weather.intervalMin` | `5`–`180` | Refresh interval in minutes. |

### Theme Engine (`theme.*`)

| Option | Values | Description |
| --- | --- | --- |
| `theme.mode` | `"dark"` \| `"light"` | Initial color polarity seeded into the **Runtime Layer** (mutable live afterward). |
| `theme.scheme` | `"tonal-spot"` \| `"vibrant"` \| `"expressive"` \| `"fidelity"` \| `"content"` \| `"neutral"` \| `"monochrome"` \| `"rainbow"` \| `"fruit-salad"` | `matugen` Material You palette generation scheme. |
| `theme.transparencyEnabled` | bool | Adaptive transparency for the **Desktop Shell**. |
| `theme.transitionKind` | `"slanted"` \| `"crossfade"` \| `"instant"` | Wallpaper transition animation. |

### Desktop Shell (`desktopShell.*`)

| Option | Values | Description |
| --- | --- | --- |
| `desktopShell.font` | `"Google Sans Flex"` \| `"Inter"` | Shell font family. |
| `desktopShell.controlCenter.layout` | `"classic"` \| `"column"` \| `"two-columns"` \| `"wide"` | Control Center layout preset. |
| `desktopShell.controlCenter.cardBehindBlocks` | bool | Wrap each Control Center block in an elevated tonal card. |
| `desktopShell.controlCenter.styles.sliders` | `"bold"` \| `"plain"` \| `"thin"` \| `"wavy"` | Slider visual style. |
| `desktopShell.controlCenter.styles.bigTiles` | `"pill"` \| `"shapes"` \| `"compact"` \| `"outline"` | Wi-Fi / Bluetooth big tile style. |
| `desktopShell.controlCenter.styles.tiles` | `"round"` \| `"shapes"` \| `"icons"` \| `"square"` | Quick toggle tile style. |
| `desktopShell.controlCenter.styles.gauges` | `"rings"` \| `"bars"` \| `"tiles"` \| `"compact"` \| `"graph"` \| `"dial"` | System gauge style. |
| `desktopShell.launcher.provider` | `"quickshell"` \| `"vicinae"` | Launcher backend for keybinds, bar button, and clipboard/emoji actions. |
| `desktopShell.launcher.modes` | bool | Enable extended Quickshell launcher modes (`>`, `?`, `$`, `>theme`, `>wallpaper`, calc). |
| `desktopShell.launcher.width` | `"compact"` \| `"standard"` \| `"wide"` | Launcher dialog width. |
| `desktopShell.launcher.density` | `"compact"` \| `"comfortable"` | Result row spacing. |
| `desktopShell.launcher.searchPosition` | `"top"` \| `"bottom"` | Search bar placement inside the launcher. |
| `desktopShell.launcher.modeBar` | bool | Show the mode switcher tab bar. |
| `desktopShell.notifications.showIcons` | bool | Show app icons on notification cards. |
| `desktopShell.notifications.progress` | bool | Render progress bars on notifications with `hints.value`. |
| `desktopShell.notifications.inlineReply` | bool | Show inline reply boxes when supported by the sending app. |

### Hyprland

| Option | Type | Description |
| --- | --- | --- |
| `monitors` | list of strings | Hyprland monitor rules, e.g. `["eDP-1, 1920x1200@60, 0x0, 1.20"]`. |
| `keyboardLayout` | string | XKB layout, e.g. `"us"`. |
| `keyboardVariant` | string | XKB variant, e.g. `"intl"`, `"dvorak"`, or `""`. |
| `hyprBlurEnable` | bool | Enable window background blur. |
| `hyprShadowEnable` | bool | Enable drop shadows. |
| `hyprAnimationsEnable` | bool | Enable Hyprland animations. |
| `hyprTouchpadEnable` | bool | Enable laptop touchpad defaults (tap-to-click, natural scroll, etc.). |
| `hyprGapsIn` / `hyprGapsOut` | int | Inner and outer window gaps. |
| `hyprBorderSize` | int | Window border thickness (`0` for borderless). |
| `hyprRounding` | int | Window corner rounding radius. |

### Applications, Services & Flatpak

Boolean toggles in `variables.nix`:

- **Apps**: `antigravityEnable`, `vscodeEnable`, `libreofficeEnable`, `telegramEnable`, `localsendEnable`, `obsStudioEnable`
- **AI CLIs** (via `llm-agents`): `claudeCodeEnable`, `openCodeEnable`, `geminiCliEnable`
- **Services**: `opensshEnable`, `cloudflareWarpEnable`, `omnirouteEnable`, `printingEnable`, `steamEnable`, `virtManagerEnable`, `nfsEnable`, `syncthingEnable`, `thunarEnable`
- **Flatpak**: `flatpakEnable` and `flatpakPackages` (list of Flathub app IDs, e.g. `["com.rustdesk.RustDesk"]`)

---

## 2. Adding Your Own Packages

Find package names on [search.nixos.org/packages](https://search.nixos.org/packages).

### Per-Host system packages (recommended)

Add packages to `hosts/<your-host>/default.nix`:

```nix
{pkgs, ...}: {
  environment.systemPackages = with pkgs; [
    htop
    vlc
    obsidian
  ];
}
```

### Shared user packages

If you want packages available across all your **Hosts**, add them in the relevant module under `modules/home/` (for example `modules/home/cli/`, `modules/home/apps/`, or `modules/home/media.nix`).

### Flatpak apps

Enable `flatpakEnable = true;` and add Flathub app IDs to `flatpakPackages` in `hosts/<your-host>/variables.nix`:

```nix
flatpakEnable = true;
flatpakPackages = [
  "com.rustdesk.RustDesk"
  "org.gimp.GIMP"
];
```

---

## 3. Customizing Hyprland (Lua)

Hyprland is configured in Lua under `modules/home/hyprland/lua/`:

- `settings.lua` — general, input, decoration, layout settings
- `keybinds.lua` — all keyboard and mouse bindings
- `animations.lua` — animation curves and timings
- `rules.lua` — window and workspace rules
- `startup.lua` — autostart commands
- `colors.lua` — reads live colors generated by the **Theme Engine**

After editing a Lua file, run `nixcli rebuild` (and `nixos-reload-shell` if needed).

---

## 4. Managing Multiple Hosts

`flake.nix` automatically discovers every folder under `hosts/` that contains a `default.nix` (excluding `hosts/default/`).

To add a second machine:

```bash
nixcli add-host <new-host> [profile]
```

Or copy `hosts/default/` manually (see [Installation Guide](installation.md#4-manual-host-setup-alternative)). To remove an old **Host**:

```bash
nixcli del-host <old-host>
```
