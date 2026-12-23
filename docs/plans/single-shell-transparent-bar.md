# Implementation Plan: Single-Style Transparent Top Bar, Status Group & Flyout Redesign

Implements [ADR-0016](../adr/0016-single-shell-transparent-bar-and-flyouts.md) and [`docs/desktop-shell.md`](../desktop-shell.md) using terms from [`GLOSSARY.md`](../../GLOSSARY.md).

- **Baseline commit at plan time**: `948a87e` (check `git log` / `git status` before starting).
- **Guideline**: Work through the phases in order, landing **one clean Conventional Commit per phase** (or splitting larger QML phases cleanly). Keep `alejandra` formatting and existing Quickshell/Nix check invariants green at every step.

---

## Global Guidelines & Invariants

1. **Declarative hard-gate**: All `desktopShell.*` options flow strictly from `hosts/<host>/variables.nix` → `modules/core/options.nix` → `modules/home/host-context.nix` → `StyleConfig.qml`. Never add them to `SettingsSchema.js`.
2. **No dead aliases**: Drop `shellStyle`, `lucid.*`, `bar.show.controlCenter`, and `bar.workspaceStyle` cleanly — no backward-compatibility shims or deprecated option aliases.
3. **Top bar invariants**:
   - Background: fully transparent, zero bottom hairline, zero pill/island/notch containers, zero dividers anywhere.
   - Hover: zero hover visual effects (`hoverGrow`, `Jelly` hover kick, hover background color, hover opacity shift). Keep `Qt.PointingHandCursor` only.
   - Contrast: per-zone `WallpaperSampler` adaptive dark/light ink; `Theme.primary` for the focused workspace glyph.
   - Scroll/middle-click: keep workspace wheel cycling, audio wheel volume, audio middle-click mute, and notifications middle-click DND.
   - Status Group trigger: left-click item → its **Flyout Menu**; right-click any **Status Group** item → Control Center; header "All controls" button in every **Flyout Menu** → Control Center.
4. **QML conventions**: Use `pragma ComponentBehavior: Bound`, Material Symbols Rounded via `MaterialSymbol`, zero `on<Capital>` property names (foregrounds use `fg*`), `textFormat: Text.PlainText` on dynamic `Text` nodes, and zero QML runtime errors/warnings in `qmllint` and offscreen Quickshell checks.
5. **Formatting**: Run `alejandra` on modified `.nix` files (CI runs `alejandra --check` in `checks/default.nix`).

---

## Phase 1 — Nix Schema, Host Configs, Fonts & Hyprland Rules

**Commit**: `refactor(config): replace dual shellStyle/lucid schema with desktopShell`

### Edits
1. **`modules/core/options.nix`**:
   - Remove `shellStyle` and the entire `lucid` submodule (including `jellyMotion`, `expressiveShapes`, `glassEnable`, `glassOpacity`, `bar.shape`, `bar.position`, `bar.notchFlare`, `bar.fullCorner`, `bar.hoverGrow`, `bar.joinDividers`, `bar.popupNotched`, `bar.styles.workspaces`, `notifications.grouped`, `osd`, `session`, `overviewAndSession`, `widgets`).
   - Add `nixos.desktopShell` submodule containing only:
     - `font` (`enum ["Google Sans Flex" "Inter"]`, default `"Google Sans Flex"`)
     - `bar`: `topMargin` (default `0`), `sideMargin` (default `4`), `spacing` (default `3`), `contentScale` (default `1.0`), `popupGap` (default `8`), `joinedGroups` (default `[["wifi" "bluetooth" "audio" "battery"]]`), `styles.{clock, tray, notifications}` (matching `docs/desktop-shell.md`).
     - `controlCenter`: `layout`, `cardBehindBlocks`, `styles.{sliders, bigTiles, tiles, gauges}` (preserve existing enums).
     - `launcher`: `modes`, `width`, `density`, `searchPosition`, `modeBar`.
     - `notifications`: `showIcons`, `progress`, `inlineReply`.
   - Under `nixos.bar`: remove `workspaceStyle` and `show.controlCenter`; add `show.weather` (bool, default `true`).
2. **`modules/core/fonts.nix`**:
   - Replace `config.nixos.shellStyle == "lucid" && config.nixos.lucid.font == "Google Sans Flex"` with `config.nixos.desktopShell.font == "Google Sans Flex"`.
3. **`modules/home/host-context.nix`**:
   - Replace `shellStyle` / `lucid` locals and `config.desktop.host.{shellStyle,lucid}` with `desktopShell`.
   - Replace `NIXOS_SHELL_STYLE` and `NIXOS_LUCID_*` env exports with clean `NIXOS_SHELL_*` vars for the kept fields only:
     - `NIXOS_SHELL_FONT`
     - `NIXOS_SHELL_BAR_TOP_MARGIN`, `NIXOS_SHELL_BAR_SIDE_MARGIN`, `NIXOS_SHELL_BAR_SPACING`, `NIXOS_SHELL_BAR_CONTENT_SCALE`, `NIXOS_SHELL_BAR_POPUP_GAP`, `NIXOS_SHELL_BAR_JOINED_GROUPS`
     - `NIXOS_SHELL_BAR_STYLE_CLOCK`, `NIXOS_SHELL_BAR_STYLE_TRAY`, `NIXOS_SHELL_BAR_STYLE_NOTIFICATIONS`
     - `NIXOS_SHELL_CC_LAYOUT`, `NIXOS_SHELL_CC_CARD_BEHIND_BLOCKS`, `NIXOS_SHELL_CC_STYLE_SLIDERS`, `NIXOS_SHELL_CC_STYLE_BIG_TILES`, `NIXOS_SHELL_CC_STYLE_TILES`, `NIXOS_SHELL_CC_STYLE_GAUGES`
     - `NIXOS_SHELL_LAUNCHER_MODES`, `NIXOS_SHELL_LAUNCHER_WIDTH`, `NIXOS_SHELL_LAUNCHER_DENSITY`, `NIXOS_SHELL_LAUNCHER_SEARCH_POSITION`, `NIXOS_SHELL_LAUNCHER_MODE_BAR`
     - `NIXOS_SHELL_NOTIFICATIONS_SHOW_ICONS`, `NIXOS_SHELL_NOTIFICATIONS_PROGRESS`, `NIXOS_SHELL_NOTIFICATIONS_INLINE_REPLY`
   - Update `NIXOS_BAR_*`: remove `NIXOS_BAR_WORKSPACE_STYLE` and `NIXOS_BAR_SHOW_CONTROL_CENTER`; add `NIXOS_BAR_SHOW_WEATHER`.
4. **`hosts/firefly/default.nix` & `hosts/default/default.nix`**:
   - Replace `shellStyle = vars.shellStyle; lucid = vars.lucid;` with `desktopShell = vars.desktopShell;`.
5. **`hosts/firefly/variables.nix` & `hosts/default/variables.nix`**:
   - Replace `shellStyle` and `lucid = { ... }` with `desktopShell = { ... }` matching `docs/desktop-shell.md` (with `firefly`'s values: `font = "Google Sans Flex"`, `topMargin = 0`, `sideMargin = 4`, `spacing = 3`, `joinedGroups = [["wifi" "bluetooth" "audio" "battery"]]`, `clock = "inline"`, `tray = "icons"`, `notifications = "dot"`, `layout = "two-columns"`, `sliders = "thin"`, `bigTiles = "pill"`, `tiles = "round"`, `gauges = "tiles"`, `launcher.width = "wide"`, `launcher.modeBar = false`, `notifications.progress = false`).
6. **`hosts/firefly/topbar.nix` & `hosts/default/topbar.nix`**:
   - Remove `workspaceStyle` and `show.controlCenter`.
   - Add `show.weather = true;`.
7. **`modules/home/hyprland/lua/rules.lua`**:
   - Remove the `nixos-widgets-blur` layer rule (keep the other `nixos-*` blur rules for popups/CC/launcher/etc.).

---

## Phase 2 — Remove Desktop Widgets & Flatten `StyleConfig` / `Style` / Core Shell

**Commit**: `refactor(shell): remove desktop widgets, clean branches, and flatten StyleConfig`

### Deletions
- Delete the entire `pkgs/nixos-shell/src/modules/widgets/` directory (all 13 widgets + `WidgetFrame.qml` + `WidgetLayer.qml` + `qmldir`).
- Delete `pkgs/nixos-shell/src/modules/topbar/BarFlare.qml` and remove its entry from `pkgs/nixos-shell/src/modules/topbar/qmldir`.

### Edits
1. **`pkgs/nixos-shell/src/shell.qml`**:
   - Remove the `Variants` block loading `modules/widgets/WidgetLayer.qml`.
   - Replace `void StyleConfig.shellStyle` with `void StyleConfig.font`.
2. **`pkgs/nixos-shell/src/services/StyleConfig.qml`**:
   - Remove `shellStyle`, `isLucid`, `hasSystemWidget`, `hasNetworkWidget`, `lucidWidgets`, and all removed properties (`jellyMotion`, `expressiveShapes`, `glassEnable`, `glassOpacity`, `barShape`, `barPosition`, `barNotchFlare`, `barFullCorner`, `barHoverGrow`, `barJoinDividers`, `barPopupNotched`, `barStyleWorkspaces`, `groupedNotifications`, `osdStyle`, `sessionLayout`, `overviewAndSession`).
   - Read strictly `NIXOS_SHELL_*` env vars for the kept properties; update `snapshot()` returned by IPC `style status`.
   - Keep `font`, `barTopMargin`, `barSideMargin`, `barSpacing`, `barContentScale`, `barPopupGap`, `barJoinedGroups`, `barStyleClock`, `barStyleTray`, `barStyleNotifications`, `ccLayout`, `ccCardBehindBlocks`, `ccStyleSliders`, `ccStyleBigTiles`, `ccStyleTiles`, `ccStyleGauges`, `launcherModes`, `launcherWidth`, `launcherDensity`, `launcherSearchPosition`, `launcherModeBar`, `notificationsShowIcons`, `notificationsProgress`, `notificationsInlineReply`.
3. **`pkgs/nixos-shell/src/services/SystemStatsService.qml`**:
   - Remove `StyleConfig.hasSystemWidget` and `StyleConfig.hasNetworkWidget` terms (around lines 40–41).
4. **`pkgs/nixos-shell/src/components/Style.qml`**:
   - Remove `isLucid`, `barShape`, `barPosition`, `barNotchFlare`, `barFullCorner`, `barHoverGrow`, `barJoinDividers`, `barPopupNotched`.
   - Hardcode: `expressiveShapes: true`, `jellyEnabled: true`, `glassEnabled: false`, `glassOpacity: 0.78`, `barIsBottom: false`.
   - Wire `barTopMargin`, `barSideMargin`, `barSpacing`, `barContentScale`, `barPopupGap`, `fontFamily` directly from `StyleConfig.*`.
5. **`pkgs/nixos-shell/src/services/internal/SettingsSchema.js` & `SettingsService.qml`**:
   - Remove `envWorkspaceStyle`, `barWorkspaceStyle`, and `barShowControlCenter`.
   - Wire `barShowWeather` to `env: "NIXOS_BAR_SHOW_WEATHER"` with `fallback: true`.
6. **Flatten `isLucid` / `lucid*` references across remaining QML modules**:
   - `components/Jelly.qml`, `components/ToggleSwitch.qml`
   - `services/Theme.qml` (remove `StyleConfig.isLucid` branching; keep the active theme behavior)
   - `modules/OsdOverlay.qml` (hardcode `pill` style, delete `notch` branch)
   - `modules/SessionScreen.qml` (hardcode `dock` layout, delete `grid` and `list` branches, bake in expressive M3 + Jelly)
   - `modules/overview/WindowOverview.qml` (bake in `overviewAndSession = true`)
   - `modules/CaptureOverlay.qml`
   - `modules/launcher/LauncherModal.qml`, `modules/launcher/ResultRow.qml` (use `StyleConfig.launcher*`)
   - `modules/controlcenter/ControlCenter.qml`, `modules/controlcenter/ControlCenterGrid.qml` (use `StyleConfig.cc*`, drop `notched` / `BarFlare`)
   - `modules/controlcenter/NotificationsSection.qml` (hardcode `grouped = true`, delete ungrouped code path, use `StyleConfig.notifications*`)

---

## Phase 3 — Transparent Top Bar, Weather Readout & Status Group

**Commit**: `feat(bar): make bar transparent, add center weather, and group status items`

### Edits
1. **`pkgs/nixos-shell/src/modules/topbar/BarItemShell.qml`**:
   - Strip all pill/island/notch background rectangles, borders, `BarFlare`s, `joinLeft`/`joinRight` hairlines, `hoverGrowDelta`, and `HoverHandler` / `itemJelly.kick()`.
   - Keep minimal layout wrapper supporting `activeItem`, `contentScale`, and horizontal gap (`padLeft`/`padRight`, tighter inner spacing when joined vs. `Style.barSpacing` when unjoined).
2. **`pkgs/nixos-shell/src/modules/topbar/WorkspaceStrip.qml`**:
   - Keep **`omanix` only**; delete `dots`, `shapes`, and `numbers` rows and `effectiveStyle` switching.
   - Remove hover opacity/color highlight (`omArea.containsMouse`); keep `Qt.PointingHandCursor`, click-to-focus, right-click overview, and scroll wheel workspace cycling.
   - Keep `Theme.primary` for the focused glyph and `adaptiveFg` for others.
3. **`pkgs/nixos-shell/src/components/BarIconBtn.qml` & `pkgs/nixos-shell/src/components/BatteryPill.qml`**:
   - Confirm zero hover background/color shifts; keep `Qt.PointingHandCursor`.
   - Accept optional `rightClicked` (or `clicked(int button)` handling `Qt.RightButton`) so **Status Group** items can open Control Center on right-click.
   - Optionally check `BatteryPill.qml` mouse handling: emit `clicked(mouse.button)` so left-click opens `PowerMenu` and right-click opens `ControlCenter` (and add optional scroll wheel on battery? Check if desired or stick strictly to existing ergonomics).
4. **`pkgs/nixos-shell/src/modules/TopBar.qml`**:
   - Delete `fullStripBg`, both screen-corner `BarFlare`s, `divider` rectangles, `useSurfaceFg = Style.isLucid`, and launcher hover fill.
   - Always use `WallpaperSampler` adaptive per-zone colors (`leftUseDarkFg`, `centerUseDarkFg`, `rightUseDarkFg`).
   - Apply `Style.barTopMargin`, `Style.barSideMargin`, and `Style.barSpacing` for unjoined items; use a tight fixed gap (e.g. `2px`) inside `StyleConfig.barJoinedGroups`.
   - **Center cluster**: keep `clock` (`accent | inline | stacked`), and immediately to its right render a compact weather readout (`visible: SettingsService.barShowWeather && WeatherService.hasData`) showing filled `MaterialSymbol` (`WeatherService.iconName`) + short temperature (`tempLabel` stripped of `C`/`F`, e.g. `"4°"`). Left-click toggles `WeatherPopup` anchored to this item; right/middle-click calls `WeatherService.refresh()`. Keep notification bell on the right side.
   - **Right side**: remove the Control Center gear `BarItemShell` completely. For every item in the **Status Group** (`wifi`, `bluetooth`, `audio`, `battery`):
     - **Left-click** → record its screen-relative center X coordinate (e.g., via `ShellState.popupAnchorX` helper) and toggle its **Flyout Menu**.
     - **Right-click** → `ShellState.toggleControlCenter()`.
     - Preserve middle-click audio mute, scroll audio volume, and middle-click notifications DND.
   - Record anchor X when clicking `clock`, `weather`, `notifications`, and `todo` too so every **Flyout Menu** opens centered under its own icon.
5. **`pkgs/nixos-shell/src/services/ShellState.qml`**:
   - Add `property real popupAnchorX: -1` (reset to `-1` when closing popups if needed) and helper `toggleAnchoredPopup(name, anchorX)` (plus `openPopup` / `togglePopup` keeping IPC callers working with default right-edge alignment when `anchorX < 0`).
6. **`pkgs/nixos-shell/src/services/WeatherService.qml`**:
   - Add a `readonly property string shortTempLabel` (e.g. `"4°"` without `C`/`F`) used by the top bar readout, keeping `tempLabel` (`"4°C"` / `"39°F"`) for `WeatherPopup`.

---

## Phase 4 — Icon-Anchored `FlyoutMenu` & Redesigned Individual Menus

**Commit 4a**: `feat(menus): anchor flyouts to bar items and share tonal M3 header chrome`
**Commit 4b**: `feat(menus): redesign wifi, bluetooth, audio, power, and weather flyouts`

### 4a. Shared `FlyoutMenu.qml` & Minor Menu Alignment
1. **`pkgs/nixos-shell/src/modules/menus/FlyoutMenu.qml`**:
   - Remove `notched` / `BarFlare` logic; always use `Style.barPopupGap` and `Style.surfaceRadiusXl`.
   - Compute horizontal `x` from `ShellState.popupAnchorX`: when `>= 0`, center `scope` under `popupAnchorX`, clamped to `[Style.barSideMargin, win.width - win.panelWidth - Style.barSideMargin]`; fall back to right-aligned (`win.width - win.panelWidth - 12`) when opened via IPC/keybind (`popupAnchorX < 0`).
   - Add an optional reusable header helper or `FlyoutHeader.qml` component inside `modules/menus/` providing: icon, title/status, inline action slot (refresh/scan/toggle), and a compact **"All controls"** (`tune` / `dashboard` icon) button calling `ShellState.openPopup("controlCenter")`.
   - Register `FlyoutHeader` in `modules/menus/qmldir` if added.
2. **`pkgs/nixos-shell/src/modules/menus/NotificationsMenu.qml`**, **`ClockMenu.qml`**, **`TodoMenu.qml`**:
   - Adopt the shared tonal header chrome + "All controls" jump button without altering functionality (keeping grouped `New` / `Earlier today` / `Earlier` notifications intact).
   - Also remove any remaining `isLucid` / `lucid*` references in `NotificationsMenu.qml`.

### 4b. Full Redesigns
1. **`pkgs/nixos-shell/src/services/BluetoothService.qml`**:
   - Add a `deviceIcon(dev)` helper mapping device class / icon metadata (e.g. `dev.icon` from `Quickshell.Bluetooth` — verify exact property name with `qmllint`/docs!) to Material Symbols (`headphones`, `headset_mic`, `keyboard`, `mouse`, `smartphone`, `speaker`, `watch`, `sports_esports`, fallback `bluetooth`).
   - Expose separated lists or section helper for **Connected**, **Paired**, and **Available** devices.
2. **`pkgs/nixos-shell/src/modules/menus/WifiMenu.qml`** (+ `wifi/` subcomponents):
   - Tonal hero header card with inline power toggle, scan, password reveal, and "All controls" button.
   - Keep `WifiTelemetryCard`, `WifiBandControls`, password reveal card, and `WifiCredentialsPrompt`, restyled onto cohesive tonal cards matching CC.
   - Use `Theme.primaryContainer` + `Theme.fgPrimaryContainer` for the active connected row instead of a harsh full-`Theme.primary` slab; keep signal, lock, and forget buttons clean.
3. **`pkgs/nixos-shell/src/modules/menus/BluetoothMenu.qml`**:
   - Tonal hero header card with adapter toggle, discovery button, and "All controls" button.
   - Grouped sections: **Connected**, **Paired**, **Available**.
   - Device-class `MaterialSymbol`, battery badge, `primaryContainer` active styling, and dedicated disconnect/forget action buttons.
4. **`pkgs/nixos-shell/src/modules/menus/AudioMenu.qml`**:
   - Tonal header card with audio status + "All controls" button.
   - Replace plain `SliderRow` with `ExpressiveSlider` configured via `StyleConfig.ccStyleSliders` (matching Control Center) for output & mic.
   - Tonal output sink (and input source if multiple exist) picker cards with `primaryContainer` active state, plus compact per-app mixer cards (`VolumeMixerSection`).
5. **`pkgs/nixos-shell/src/modules/menus/PowerMenu.qml`**:
   - Tonal hero card showing battery charge progress bar + percentage + time remaining / wattage / health chips + dark/light mode toggle + "All controls" button.
   - Power profile pill switcher (`PowerProfileSection`), compact 4-tile system stats strip (CPU, RAM, temp, uptime), and tonal lock/suspend/reboot/poweroff icon row.
6. **`pkgs/nixos-shell/src/modules/WeatherPopup.qml`**:
   - Migrate from standalone `PanelWindow` to `FlyoutMenu` (`popupName: "weather"`, `layerNamespace: "nixos-weather"`).
   - Keep hero condition/temp, 2×2 metrics grid, and sunrise/sunset footer, styled with the shared tonal header (including refresh, settings, and "All controls" buttons).

---

## Phase 5 — Settings Window, Checks & Docs Cleanup

**Commit 5a**: `refactor(settings): align BarPage and AboutPage with desktopShell`
**Commit 5b**: `test(checks): update eval and quickshell checks for desktopShell`
**Commit 5c**: `docs: retire lucid-style docs and ADR-0015`

### 5a. Settings Window
1. **`pkgs/nixos-shell/src/modules/settings/BarPage.qml`**:
   - Remove the `dots` / `omanix` workspace style switcher and the `Control Center` gear icon toggle.
   - Add a `Weather` toggle bound to `SettingsService.barShowWeather`.
2. **`pkgs/nixos-shell/src/modules/settings/AboutPage.qml`** & **`SectionCard.qml`** & **`SettingsWindow.qml`**:
   - Remove `isLucid` / `lucid*` branching; show read-only `desktopShell.*` summary card in `AboutPage.qml`.

### 5b. Checks
1. **`checks/eval/shell-style.nix`** (rename to `desktop-shell.nix` or keep name and update `checks/eval/default.nix`):
   - Assert single `desktopShell` options and `NIXOS_SHELL_*` env vars.
   - Assert removed options do NOT exist (`shellStyle`, `lucid`, `bar.workspaceStyle`, `bar.show.controlCenter`).
   - Assert `NIXOS_BAR_SHOW_WEATHER == "1"` on `firefly` and `default`.
   - Assert `google-sans-flex` is installed iff `desktopShell.font == "Google Sans Flex"`.
2. **`checks/quickshell/style-config.nix`**:
   - Verify stale `settings.json` attempting to shadow `desktopShell` / `shellStyle` / `lucid*` / `font` / `ccLayout` is rejected and absent from `settings status`.
   - Verify `style status` returns all kept `NIXOS_SHELL_*` values and none of the removed keys (`shellStyle`, `isLucid`, `lucidWidgets`, etc.).
   - Verify zero QML errors in the offscreen Quickshell log.

### 5c. Docs Cleanup
- Delete `docs/lucid-style.md` and `docs/adr/0015-declarative-lucid-style-layer.md` (git preserves history, per `docs/adr/` guidelines).
- Remove the `> Target Architecture` banner from `docs/desktop-shell.md`.
- Note in `docs/adr/0008-modular-flyout-menus-and-minimal-bar.md` or delete if fully superseded by `0016` (prefer keeping `0008`'s BlueZ/no-hyprsunset history or copying those two sentences into `0016` before deleting `0008`).

---

## Verification Checklist

Run these before declaring implementation done:
1. `alejandra --check` (or `nix flake check` formatting check) on modified Nix files.
2. `nix build .#checks.x86_64-linux.eval-shell-style` (or renamed check), `.#checks.x86_64-linux.quickshell-style-config`, `.#checks.x86_64-linux.quickshell-lint` (and `hyprland-lua` / `runtime-wiring` / full `nix flake check` as appropriate).
3. `grep -rn "shellStyle\|isLucid\|StyleConfig\.lucid\|BarFlare\|WidgetLayer\|nixos-widgets-blur\|barShowControlCenter\|barWorkspaceStyle" pkgs/ modules/ hosts/ checks/` → expect zero hits.
4. Manual live smoke test on `firefly` after `nixos-rebuild switch`:
   - Transparent bar with zero pills, hairlines, dividers, or hover effects over both light and dark wallpapers.
   - `omanix` workspaces only; wheel switches workspaces.
   - Weather `[icon] [temp°]` appears right of clock once fetched; left-click opens icon-anchored `WeatherPopup`, right/middle-click refreshes.
   - No gear icon on right; `wifi / bluetooth / audio / battery` grouped tightly; left-click opens redesigned icon-anchored flyout; right-click opens right-aligned `ControlCenter`.
   - Every flyout has working "All controls" button jumping to `ControlCenter`.
   - `BluetoothMenu` shows device-class icons + Connected/Paired/Available + battery + disconnect/forget.
   - `AudioMenu` uses `ExpressiveSlider` matching `controlCenter.styles.sliders`.
   - `SettingsWindow` → Bar has Weather toggle and no Control Center / workspace style toggles; About shows `desktopShell.*`.
