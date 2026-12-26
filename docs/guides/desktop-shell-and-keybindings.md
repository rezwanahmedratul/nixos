# Desktop Shell & Keybindings

This configuration uses a custom Quickshell QML **Desktop Shell** (`nixos-shell`) paired with Hyprland. Everything is styled with Material 3 Expressive components and live colors from the **Theme Engine**.

---

## 1. Top Bar & Interactions

The top bar sits transparently along the top edge with adaptive foreground ink that automatically stays readable over light or dark wallpapers.

### Left side
- **Launcher button** — **left-click** opens the launcher (`quickshell` or `vicinae`); **right-click** toggles the Control Center.
- **Workspaces strip** — click a workspace to switch; **right-click** opens Window Overview; **scroll** over the strip to cycle workspaces.

### Center
- **Clock Actions** (left of clock) — hover-reveal quick-action icons (`screenshot`, `ocr`, `record`, `warp`, `lidGuard`). Active states remain subtly visible while idle items stay hidden.
- **Clock** — **left-click** opens the `ClockMenu` flyout; **right-click** opens the Control Center; **middle-click** toggles full date.
- **Weather** — shows `[icon] [temp°]` next to the clock once weather data has loaded. **Left-click** opens `WeatherPopup`; **right-click** or **middle-click** refreshes weather data.
- **Updates Menu** (right of clock) — swaps to the `system_update_alt` icon without a numeric badge when flake updates exist; hover-reveal when current. **Left-click** opens the Updates flyout; **right-click** or **middle-click** refreshes update status.

### Right side
- **Active indicators** — appear only when active (screen recording, microphone, timer, Caps Lock, keyboard layout, **Stay Awake**, Do Not Disturb).
- **System tray** — app tray icons (`icons` or `collapsed` style).
- **Notifications bell** — **left-click** opens `NotificationsMenu`; **middle-click** toggles Do Not Disturb.
- **Todo icon** — optional (`bar.show.todo = true`).
- **Status Group** (`wifi`, `bluetooth`, `brightness`, `audio`, `battery`):
  - **Left-click** any icon → opens its single-purpose **Flyout Menu** anchored right below that icon (`WifiMenu`, `BluetoothMenu`, `AudioMenu`, `PowerMenu`, etc.).
  - **Right-click** any icon → contextual quick-toggle: Wi-Fi toggle, Bluetooth adapter toggle, Audio mute/unmute, Battery **Stay Awake** toggle, or **Control Center** for Brightness.
  - **Middle-click** — Audio toggles mute; Battery toggles **Stay Awake**.
  - **Scroll** over audio → adjusts volume.
  - **Control Center** opens via `SUPER + C`, right-clicking the Launcher button, Clock, or Brightness icon, the header button inside **Flyout Menus**, or IPC.

---

## 2. Launcher Providers

Choose your launcher in `hosts/<your-host>/variables.nix`:

```nix
desktopShell.launcher.provider = "vicinae"; # or "quickshell"
```

- **`quickshell`**: Built-in Material You launcher with modes (`>` commands, `>theme`, `>wallpaper`, `?` help, `$` shell, inline calculator).
- **`vicinae`**: Fast external launcher themed live with the `matugen` theme. Keybindings for launcher (`ALT + SPACE` / `SUPER + SHIFT + RETURN`), clipboard history (`SUPER + CTRL + V`), and emoji picker (`SUPER + E`) automatically route to Vicinae when selected.

---

## 3. Session Modes: Stay Awake & Lid Guard

These two modes are intentionally separate:

- **Stay Awake** (`SUPER + CTRL + I`): Suppresses automatic idle dimming, locking, display blanking, and idle suspend. Closing your laptop lid still follows normal lid-close behavior.
- **Lid Guard** (`SUPER + CTRL + G`): Prevents closing the laptop lid from suspending the machine (clamshell use). Idle timeouts and manual suspend still work normally.

---

## 4. Login Screen & Lockscreen

- **Login Screen**: The `qylock` SDDM Wayland greeter shown at boot and logout. Change its theme via `loginTheme` in `variables.nix`.
- **Lockscreen**: The in-session session-lock overlay triggered by `SUPER + CTRL + L` (runs `qylock-lock`). When enabled, password, fingerprint, and Howdy face authentication run cleanly on split PAM stacks.

---

## 5. Complete Hyprland Keybindings

The default modifier is `SUPER`. You can view the live cheatsheet anytime with `SUPER + CTRL + K`.

### Applications & Utilities

| Keybinding | Action |
| --- | --- |
| `SUPER + RETURN` | Open default terminal (`alacritty`, `kitty`, or `ghostty`) |
| `SUPER + B` | Zen Browser |
| `SUPER + F` | Files (Nautilus) |
| `SUPER + Y` | Files (Yazi in terminal) |
| `SUPER + ALT + M` | Audio control (`pavucontrol`) |
| `SUPER + ALT + C` | Color picker (`hyprpicker -a`) |

### Desktop Shell & Session

| Keybinding | Action |
| --- | --- |
| `ALT + SPACE` | Open launcher (`quickshell` or `vicinae`) |
| `SUPER + SHIFT + RETURN` | Open launcher (`quickshell` or `vicinae`) |
| `SUPER + CTRL + V` | Clipboard history |
| `SUPER + E` | Emoji picker |
| `SUPER + TAB` | Window overview |
| `SUPER + C` | Toggle Control Center |
| `SUPER + M` | Toggle Notifications flyout |
| `SUPER + SHIFT + N` | Toggle Do Not Disturb |
| `SUPER + CTRL + COMMA` | Notification keyboard mode |
| `SUPER + SHIFT + W` | Wallpaper picker |
| `SUPER + CTRL + W` | Wallhaven browser |
| `SUPER + ALT + W` | Next wallpaper |
| `SUPER + CTRL + L` | Lock screen (**Lockscreen**) |
| `SUPER + CTRL + I` | Toggle **Stay Awake** |
| `SUPER + CTRL + G` | Toggle **Lid Guard** |
| `SUPER + CTRL + K` | Keybindings cheatsheet |
| `SUPER + ESCAPE` | Session / Power screen |
| `SUPER + ALT + 0` | Reload **Desktop Shell** & Hyprland (`nixos-reload-shell`) |
| `SUPER + ALT + P` | Power off |
| `SUPER + ALT + R` | Reboot |
| `SUPER + SHIFT + C` | Exit Hyprland |

### Screenshots, OCR & Screen Recording

| Keybinding | Action |
| --- | --- |
| `PRINT` / `SUPER + S` / `SUPER + SHIFT + Z` | Region screenshot overlay |
| `SUPER + SHIFT + S` | Full-output screenshot |
| `SUPER + SHIFT + A` | OCR text capture (region) |
| `SUPER + SHIFT + O` | Scan QR code (sensitive) |
| `SUPER + CTRL + R` | Toggle screen recorder |

### Window Management

| Keybinding | Action |
| --- | --- |
| `SUPER + BACKSLASH` | Cycle workspace layout (`dwindle` / `floating` / `scrolling`) |
| `SUPER + SHIFT + BACKSPACE` | Toggle window gaps |
| `SUPER + CTRL + Z` | Zoom in |
| `SUPER + CTRL + ALT + Z` | Reset zoom |
| `SUPER + SHIFT + P` / `XF86Display` | Toggle Mirror / Extend display |
| `SUPER + X` | Close active window |
| `SUPER + SHIFT + F` | Fullscreen |
| `SUPER + CTRL + F` | Toggle floating |
| `SUPER + ALT + F` | Float all windows on workspace |
| `SUPER + P` | Toggle pseudo-tile |
| `SUPER + SHIFT + I` | Toggle dwindle split |
| `SUPER + ALT + G` | Toggle window group |
| `SUPER + H/J/K/L` (or Arrow keys) | Focus left / down / up / right |
| `SUPER + SHIFT + H/J/K/L` (or Arrow keys) | Move window left / down / up / right |
| `SUPER + ALT + H/J/K/L` (or Arrow keys) | Swap window left / down / up / right |
| `SUPER + -` / `SUPER + =` | Shrink / grow width (hold to repeat) |
| `SUPER + SHIFT + -` / `SUPER + SHIFT + =` | Shrink / grow height (hold to repeat) |
| `ALT + TAB` / `ALT + SHIFT + TAB` | Cycle windows forward / backward |
| `SUPER + Left Drag` | Move floating/tiled window with mouse |
| `SUPER + Right Drag` | Resize window with mouse |

### Workspaces

| Keybinding | Action |
| --- | --- |
| `SUPER + 1..0` | Switch to workspace 1–10 |
| `SUPER + SHIFT + 1..0` | Move active window to workspace 1–10 |
| `SUPER + SPACE` | Toggle special (scratchpad) workspace |
| `SUPER + SHIFT + SPACE` | Move active window to special workspace |
| `SUPER + CTRL + LEFT` / `SUPER + CTRL + RIGHT` | Previous / next workspace |
| `SUPER + Scroll Down` / `SUPER + Scroll Up` | Next / previous workspace |

### Hardware Keys

| Key | Action |
| --- | --- |
| `XF86AudioRaiseVolume` / `LowerVolume` | Volume ±5% with OSD |
| `XF86AudioMute` / `MicMute` | Toggle speaker / microphone mute |
| `XF86MonBrightnessUp` / `Down` | Brightness ±5% with OSD (`ALT` ±1%, `SHIFT` 100%/1%) |
| `XF86AudioPlay` / `Pause` / `Next` / `Prev` | Media playback (`playerctl`) |
| `Caps_Lock` | Caps Lock OSD indicator |

> To customize any keybinding, edit [`modules/home/hyprland/lua/keybinds.lua`](../../modules/home/hyprland/lua/keybinds.lua) and run `nixcli rebuild`.
