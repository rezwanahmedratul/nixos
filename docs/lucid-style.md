# Declarative `lucid` Shell Style Layer

`nixos-shell` supports two declarative **Shell Styles** controlled from `hosts/<host>/variables.nix`:

- **`clean`** *(default)* — the original minimal **Desktop Shell** with `Inter`, adaptive wallpaper foregrounds, flat top bar, classic single-column Control Centre, and `matugen` wallpaper colors.
- **`lucid`** — cherry-picked Lucid aesthetics and features ported natively into `pkgs/nixos-shell`.

Implements [ADR-0015](adr/0015-declarative-lucid-style-layer.md) using terms from [GLOSSARY.md](../GLOSSARY.md).

## Hard-Gated Declarative Boundary

All `shellStyle` and `lucid.*` options are read strictly from the **Declarative Layer** (`NIXOS_SHELL_STYLE` and `NIXOS_LUCID_*` exported by `modules/home/host-context.nix`) through the read-only `StyleConfig` QML singleton. They are intentionally excluded from `SettingsSchema.js`, so `$XDG_STATE_HOME/nixos/settings.json` can never read, write, or shadow a switch back to `clean`.

Flipping `shellStyle = "clean"` and running `nixos-rebuild switch` immediately restores the original **Desktop Shell** and forces `nixos-theme` back to `matugen`.

## Configuration (`hosts/<host>/variables.nix`)

Item visibility (`show.*`), bar height, 24-hour clock, and workspace style remain owned by `hosts/<host>/topbar.nix`. `variables.nix` owns `shellStyle` and `lucid.*`:

```nix
shellStyle = "lucid"; # "clean" | "lucid"

lucid = {
  # Typography & look
  font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
  jellyMotion = true;        # damped spring motion (Jelly.qml)
  expressiveShapes = true;   # M3 Expressive corner radii
  glassEnable = true;        # translucent glass surfaces
  glassOpacity = 0.85;       # 0.0 – 1.0

  # Theme Engine palette source
  palette = "matugen"; # "matugen" | "catppuccin-mocha" | "gruvbox" | "nightfox" | "nord" | "tokyo-night"

  # Bar chrome (item visibility stays in topbar.nix)
  bar = {
    shape = "islands"; # "islands" | "notches" | "full"
    position = "top";  # "top" | "bottom"
    joinedGroups = [
      ["wifi" "bluetooth" "audio"]
    ];
  };

  # Overlays
  controlCenterLayout = "grid"; # "classic" | "grid"
  launcherModes = true;         # >, >theme, >wallpaper, ?, $, inline calculator
  groupedNotifications = true;  # app-grouped notifications, progress bars, inline reply
  notchOsd = true;              # edge-flush notch OSD opposite the bar
  overviewAndSession = true;    # expressive glass + Jelly on Overview & SessionScreen

  # Declarative Desktop Widgets (no drag-to-arrange Edit mode)
  widgets = [
    {
      type = "clock";
      variant = "default"; # or "compact"
      anchor = "top-left";
      offsetX = 16;
      offsetY = 16;
    }
    {
      type = "shortcuts";
      anchor = "bottom-right";
      shortcuts = [
        { label = "Files"; icon = "folder"; exec = "xdg-open ~"; }
      ];
    }
  ];
};
```

## Fixed Palettes (`nixos-theme`)

When `shellStyle = "lucid"` and `lucid.palette` is set to a **Fixed Palette**, `nixos-theme` renders all 13 templates (`colors.json`, Hyprland, Alacritty, Kitty, Ghostty, OSC, GTK 3/4, Qt6, Zen, `nixvim`, `tmux`, and the `vtrgb` **Boot Console**) using built-in dark and light Material 3 token JSON files under `pkgs/nixos-theme/palettes/`.

From the CLI:

```sh
nixos-theme --palette tokyo-night -m dark /path/to/wallpaper.png
nixos-theme --palette catppuccin-mocha -m light
```

When `NIXOS_SHELL_STYLE != "lucid"`, omitting `--palette` always defaults to `matugen` even if `NIXOS_LUCID_PALETTE` is set.

## Extended Launcher Modes

When `lucid.launcherModes = true`, typing prefixes in the `apps` launcher activates extended modes with a header badge:

| Prefix / Input | Mode | Action |
|---|---|---|
| `>` | `CMD` | Power, session, wallpaper, and theme commands |
| `>theme [query]` | `THEME` | Switch dark/light mode or **Fixed Palette** |
| `>wallpaper` / `>wp` | `WP` | Open the wallpaper picker |
| `?<query or url>` | `WEB` / `URL` | Open URL directly or search DuckDuckGo / Google / GitHub |
| `$<command>` | `RUN` | Run command in background or terminal |
| `<math expr>` | `CALC` | Safe inline arithmetic (`+ - * / % ^ ( )`), copy on Enter |

Existing `apps`, `power`, `clipboard`, and `emoji` modes remain unchanged.

## Desktop Widgets (13 Types)

Widgets render on `WlrLayer.Bottom` inside individual compact windows sized to their card, only when `shellStyle == "lucid"` and `lucid.widgets` is non-empty.

Supported `type` values (other names fail Nix evaluation):

- **Service-backed**: `clock`, `calendar`, `weather`, `battery`, `todo`, `timer`, `glance`, `search`
- **System / config**: `system`, `progress`, `thermals` (`/sys/class/hwmon`), `network` (`/proc/net/dev` + `NetworkService`), `shortcuts` (`shortcuts = [ { label, icon, exec } ]`)

Common fields: `type` (required), `variant` (default `"default"`), `anchor` (`top-left`, `top-center`, `top-right`, `center-left`, `center`, `center-right`, `bottom-left`, `bottom-center`, `bottom-right`), `offsetX` (`0`), `offsetY` (`0`).

## Explicitly Excluded

Per [ADR-0015](adr/0015-declarative-lucid-style-layer.md): `qt6.qtmultimedia`, Dock, live video wallpapers, Desktop icons, interactive Edit mode, drag-and-drop Control Centre editor, synthesized sounds, media/lyrics/visualizer/`cava` widgets, and replacing `qylock`.
