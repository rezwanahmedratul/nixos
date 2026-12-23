# Declarative `lucid` Shell Style Layer

`nixos-shell` supports two declarative **Shell Styles** controlled from `hosts/<host>/variables.nix`:

- **`clean`** *(default)* — the original minimal **Desktop Shell** with `Inter`, adaptive wallpaper foregrounds, flat top bar, classic single-column Control Centre, and `matugen` wallpaper colors.
- **`lucid`** — cherry-picked Lucid aesthetics and features ported natively into `pkgs/nixos-shell`.

Implements [ADR-0015](adr/0015-declarative-lucid-style-layer.md) using terms from [GLOSSARY.md](../GLOSSARY.md).

## Hard-Gated Declarative Boundary

All `shellStyle` and `lucid.*` options are read strictly from the **Declarative Layer** (`NIXOS_SHELL_STYLE` and `NIXOS_LUCID_*` exported by `modules/home/host-context.nix`) through the read-only `StyleConfig` QML singleton. They are intentionally excluded from `SettingsSchema.js`, so `$XDG_STATE_HOME/nixos/settings.json` can never read, write, or shadow a switch back to `clean`.

Flipping `shellStyle = "clean"` and running `nixos-rebuild switch` immediately restores the original **Desktop Shell**. All palettes derive live from the active wallpaper via `matugen` (dark/light polarity and Material You scheme).

## Configuration (`hosts/<host>/variables.nix`)

Item visibility (`show.*`), bar height, 24-hour clock, and default workspace style remain owned by `hosts/<host>/topbar.nix`. `variables.nix` owns `shellStyle` and the nested `lucid.*` submodules:

```nix
shellStyle = "lucid"; # "clean" | "lucid"

lucid = {
  # Typography, motion & frosted glass
  font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
  jellyMotion = true;        # damped spring motion (Jelly.qml)
  expressiveShapes = true;   # M3 Expressive corner radii
  glassEnable = true;        # translucent glass backed by Hyprland blur
  glassOpacity = 0.78;       # 0.0 – 1.0

  # Bar geometry & per-module styles (visibility/height stay in topbar.nix)
  bar = {
    shape = "islands";     # "islands" | "notches" | "full"
    position = "top";      # "top" | "bottom"
    topMargin = 10;        # islands outer margin (0 when flush)
    sideMargin = 16;       # left/right bar margin
    spacing = 8;           # gap between unjoined islands
    notchFlare = 14;       # concave flare radius on notched chrome
    fullCorner = 0;        # concave screen-corner fillets beneath "full" bar
    hoverGrow = 3;         # hover expansion delta for pills
    contentScale = 1.0;    # 0.75 – 1.5
    joinedGroups = [
      ["wifi" "bluetooth" "audio"]
    ];
    joinDividers = true;   # hairline divider inside joined groups
    popupNotched = false;  # attach Control Center & flyouts flush with flares
    popupGap = 8;          # gap when popupNotched = false
    styles = {
      clock = "accent";         # "accent" | "inline" | "stacked"
      tray = "icons";           # "icons" | "collapsed"
      notifications = "badge";  # "dot" | "badge"
      workspaces = "inherit";   # "inherit" | "shapes" | "numbers"
    };
  };

  # Control Centre layout presets & block style catalogs (no drag-and-drop editor)
  controlCenter = {
    layout = "column";       # "classic" | "column" | "two-columns" | "wide"
    cardBehindBlocks = true; # elevated tonal card behind each block
    styles = {
      sliders = "bold";      # "bold" | "plain" | "thin" | "wavy"
      bigTiles = "pill";     # "pill" | "shapes" | "compact" | "outline"
      tiles = "round";       # "round" | "shapes" | "icons" | "square"
      gauges = "rings";      # "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
    };
  };

  # Launcher
  launcher = {
    modes = true;              # >, >theme, >wallpaper, ?, $, inline calc
    width = "standard";        # "compact" | "standard" | "wide"
    density = "compact";       # "compact" | "comfortable"
    searchPosition = "bottom"; # "top" | "bottom"
    modeBar = true;            # visible Apps / Power / Clipboard / Emoji pill bar
  };

  # Notification Centre
  notifications = {
    grouped = true;      # New / Earlier today / Earlier buckets + stacked cards
    showIcons = true;    # leading app avatar/badge
    progress = true;     # progress bars from hints.value
    inlineReply = true;  # inline reply input when supported
  };

  # OSD & Session Screen
  osd = {
    style = "notch"; # "notch" | "pill"
  };
  session = {
    layout = "dock"; # "dock" | "grid" | "list"
  };
  overviewAndSession = true; # expressive M3 glass + Jelly motion

  # Declarative Desktop Widgets (no drag-to-arrange Edit mode)
  widgets = [
    {
      type = "clock";
      variant = "dial"; # "dial" | "digital" | "compact"
      anchor = "bottom-left";
      offsetX = 24;
      offsetY = -360;
    }
    {
      type = "system";
      variant = "both"; # "gauges" | "graph" | "both"
      anchor = "top-right";
      offsetX = -24;
      offsetY = 172;
    }
  ];
};
```

## Theme Engine (`matugen`-Only)

All colors derive live from the active wallpaper via `nixos-theme` (`matugen` dark/light mode and Material You scheme selection). Fixed palettes were retired to keep one wallpaper-driven pipeline across the **Desktop Shell**, Hyprland borders, terminals, GTK, Qt, Zen, `nixvim`, `tmux`, and the **Boot Console**.

## Hyprland Frosted Glass Blur

`modules/home/hyprland/lua/rules.lua` enables compositor blur with `ignore_alpha = 0.2` across `nixos_blur_layers` (including `nixos-bar`, `nixos-control-center`, `nixos-notifications`, `nixos-launcher`, `nixos-osd`, `nixos-session`) and a regex rule for `^nixos-widget-.*$` so translucent `glassOpacity` surfaces (`0.72–0.85`) blur cleanly over the active wallpaper.

## Extended Launcher Modes

When `lucid.launcher.modes = true`, typing prefixes in the `apps` launcher activates extended modes with a header badge:

| Prefix / Input | Mode | Action |
|---|---|---|
| `>` | `CMD` | Power, session, wallpaper, and theme commands |
| `>theme [query]` | `THEME` | Switch dark/light mode or `matugen` Material You scheme |
| `>wallpaper` / `>wp` | `WP` | Open the wallpaper picker |
| `?<query or url>` | `WEB` / `URL` | Open URL directly or search DuckDuckGo / Google / GitHub |
| `$<command>` | `RUN` | Run command in background or terminal |
| `<math expr>` | `CALC` | Safe inline arithmetic (`+ - * / % ^ ( )`), copy on Enter |

Existing `apps`, `power`, `clipboard`, and `emoji` modes remain intact.

## Desktop Widgets (13 Types)

Widgets render on `WlrLayer.Bottom` inside individual compact windows sized to their card, only when `shellStyle == "lucid"` and `lucid.widgets` is non-empty.

Supported `type` values (other names fail Nix evaluation):

- **Clock & Calendar**: `clock` (scalloped analog `dial`, oversized `digital`, or `compact`), `calendar` (bold month + muted year, weekend highlight, dimmed out-of-month days, polygonal heptagon today badge)
- **Weather & Battery**: `weather` (tonal hero card), `battery` (thick capsule bar with percentage inside)
- **System & Network**: `system` (`gauges` 3-ring ArcGauge / `graph` live SparkLine / `both`), `network` (auto-scaling RX/TX SparkLine), `thermals` (`/sys/class/hwmon`)
- **Productivity & Utils**: `todo` (interactive checkboxes + `+ Add a task`), `timer` (circular ArcGauge countdown ring), `progress` (Day/Month/Year bars), `glance` (greeting + status chips), `shortcuts` (`shortcuts = [ { label, icon, exec } ]`), `search` (launcher trigger bar)

Common fields: `type` (required), `variant` (default `"default"`), `anchor` (`top-left`, `top-center`, `top-right`, `center-left`, `center`, `center-right`, `bottom-left`, `bottom-center`, `bottom-right`), `offsetX` (`0`), `offsetY` (`0`).

## Explicitly Excluded

Per [ADR-0015](adr/0015-declarative-lucid-style-layer.md): `qt6.qtmultimedia`, fixed palettes, Dock, live video wallpapers, Desktop icons, interactive Edit mode, drag-and-drop Control Centre editor, synthesized sounds, media/lyrics/visualizer/`cava` widgets, and replacing `qylock`.
