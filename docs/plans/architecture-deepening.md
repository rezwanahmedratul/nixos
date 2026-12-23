# Architecture Deepening Implementation Plan

Phased plan from the `/improve-codebase-architecture` + `/grill-with-docs` session (2026-12-24).
Reference report: `/tmp/architecture-review-20261224-000349.html`
Updated ADR: [0016-single-shell-transparent-bar-and-flyouts.md](../adr/0016-single-shell-transparent-bar-and-flyouts.md)

## Decisions Locked In

- **Single source of truth for shell/bar options**: `modules/core/options.nix` remains the authoritative schema and defaults. `modules/home/host-context.nix` serializes them to QML as JSON payloads rather than duplicated per-key env vars.
- **`topbar.nix` dropped**: All top-bar host overrides live under `bar = { ... };` in `hosts/<host>/variables.nix` (already migrated and uncommitted in the current working tree).
- **`Style.qml` kept**: Remains the single QML read point for bar geometry, font, and rounding.
- **Pure JS math tests via `node`**: Extracted pure helpers from `WallpaperSampler.qml` and `CaptureOverlay.qml` are tested with `node` (fast, zero Qt startup). Offscreen `quickshell` stays reserved for IPC and QML lint.
- **`FlyoutHeader` "All controls" button**: Shown on **all** Flyout Menus that share `FlyoutHeader` (including `NotificationsMenu` and `ClockMenu`).
- **Commit strategy**: Make **multiple small, logical commits** — one commit per phase (starting with committing the already-done `topbar.nix` merge as Phase 0).

---

## Phase 0 — Commit `topbar.nix` → `variables.nix` merge (already done in working tree)

**Files**: `hosts/firefly/variables.nix`, `hosts/firefly/default.nix`, `hosts/firefly/topbar.nix` (deleted), `hosts/default/variables.nix`, `hosts/default/default.nix`, `hosts/default/topbar.nix` (deleted), `checks/eval/shell-style.nix`, `pkgs/nixos-shell/src/modules/settings/BarPage.qml`, `docs/adr/0016-single-shell-transparent-bar-and-flyouts.md`, `docs/desktop-shell.md`.

- Note: `hosts/firefly/variables.nix` preserves `bar.show.weather = false` as it was in `hosts/firefly/topbar.nix`, while `checks/eval/shell-style.nix` line 106 still asserts `fireflyEnv.NIXOS_BAR_SHOW_WEATHER == "1"`. Reconcile that assertion with the intended `firefly` default before committing Phase 0.
- **Verify**: `nix eval --json .#nixosConfigurations.firefly.config.nixos.bar` and `nix build .#checks.x86_64-linux.eval-shell-style`.
- **Commit**: `refactor(hosts): merge topbar.nix into variables.nix`

---

## Phase 1 — Collapse Declarative-to-Runtime shell option plumbing

**Files**:
- `modules/core/options.nix`
- `modules/home/host-context.nix`
- `pkgs/nixos-shell/src/services/StyleConfig.qml`
- `pkgs/nixos-shell/src/services/SettingsService.qml`
- `pkgs/nixos-shell/src/services/internal/SettingsSchema.js`
- `pkgs/nixos-shell/src/components/Style.qml`
- `pkgs/nixos-shell/src/modules/TopBar.qml` (read geometry/style through `Style.qml` where appropriate)
- `checks/eval/shell-style.nix`
- `checks/quickshell/style-config.nix`

**Tasks**:
1. Remove duplicated fallback defaults from `modules/home/host-context.nix` — read directly from `config.nixos.bar` and `config.nixos.desktopShell` (already defaulted by `options.nix`).
2. Serialize hard-gated declarative shell/bar config and live `bar` defaults into compact JSON env payloads (keeping any legacy env vars only if required by external scripts — confirm with `git grep NIXOS_SHELL_` / `git grep NIXOS_BAR_`).
3. Update `StyleConfig.qml` and `SettingsService.qml` to parse those JSON payloads with clean defaults.
4. Remove dead key `barShowActiveApp` from `SettingsSchema.js` and `SettingsService.qml`.
5. Keep `Style.qml` as the single QML read point for bar geometry, font, and rounding.
6. Update `checks/eval/shell-style.nix` and `checks/quickshell/style-config.nix` to test the JSON payload seam without duplicating 24+ key lists.

- **Verify**: `eval-shell-style`, `quickshell-style-config`, `quickshell-lint`.
- **Commit**: `refactor(shell): unify declarative-to-runtime shell options via JSON payloads`

---

## Phase 2 — Deepen `TopBar`, dedupe glyphs, extract `WallpaperSampler` math

**Files**:
- `pkgs/nixos-shell/src/modules/TopBar.qml`
- `pkgs/nixos-shell/src/modules/topbar/BarGroupHelper.js` (delete)
- `pkgs/nixos-shell/src/modules/topbar/BarItemShell.qml` (delete)
- `pkgs/nixos-shell/src/modules/topbar/WallpaperSampler.qml`
- `pkgs/nixos-shell/src/services/internal/WallpaperMath.js` (new)
- `pkgs/nixos-shell/src/services/AudioService.qml`
- `pkgs/nixos-shell/src/services/BluetoothService.qml`

**Tasks**:
1. Fold `BarGroupHelper.js` and `BarItemShell.qml` into `TopBar.qml` and delete both shallow files.
2. Move headphone-aware audio glyph resolution into `AudioService.audioIcon()` and remove the duplicate `audioGlyph()` / `isHeadphonesSink()` / `bluetoothGlyph()` helpers from `TopBar.qml` (reuse `BluetoothService.iconGlyph()` directly).
3. Extract `WallpaperSampler.qml`'s pure WCAG luminance, contrast ratio, ink selection, and `PreserveAspectCrop` geometry math into `services/internal/WallpaperMath.js`; leave `WallpaperSampler.qml` as a thin `Canvas` pixel-sampling adapter.
4. Add `node`-runnable unit tests for `WallpaperMath.js`.

- **Verify**: `node` test for `WallpaperMath.js`, `quickshell-lint`, and `quickshell` offscreen check.
- **Commit**: `refactor(topbar): fold shallow helpers, dedupe glyphs, extract wallpaper math`

---

## Phase 3 — Data-drive `ShellState` popup registry & add `brightnessMenu` IPC

**Files**:
- `pkgs/nixos-shell/src/services/ShellState.qml`
- `pkgs/nixos-shell/src/modules/menus/BrightnessMenu.qml` (if needed)
- `checks/quickshell/ipc.nix`

**Tasks**:
1. Centralize the list of transient popups / Flyout Menus in `ShellState.qml` so open-state, toggle helpers, and IPC stay consistent.
2. Preserve all existing `toggle*()` method names and `IpcHandler` target names for keybind/script compatibility.
3. Add the missing `toggleBrightnessMenu()` method and `brightnessMenu` `IpcHandler`.
4. Extend `checks/quickshell/ipc.nix` to cover all Flyout Menus (`wifiMenu`, `bluetoothMenu`, `audioMenu`, `brightnessMenu`, `powerMenu`, `clockMenu`, `todoMenu`, plus existing ones).

- **Verify**: `quickshell-ipc`, `quickshell-lint`.
- **Commit**: `refactor(shell): centralize ShellState popup registry and add brightnessMenu IPC`

---

## Phase 4 — Consolidate Flyout Menu controls & fix `AudioMenu` input seam

**Files**:
- `pkgs/nixos-shell/src/modules/menus/FlyoutHeader.qml`
- `pkgs/nixos-shell/src/modules/menus/NotificationsMenu.qml`
- `pkgs/nixos-shell/src/modules/menus/ClockMenu.qml`
- `pkgs/nixos-shell/src/modules/menus/AudioMenu.qml`
- `pkgs/nixos-shell/src/modules/menus/BrightnessMenu.qml`
- `pkgs/nixos-shell/src/modules/menus/WifiMenu.qml`
- `pkgs/nixos-shell/src/modules/menus/wifi/*` (fold back & delete)
- `pkgs/nixos-shell/src/modules/controlcenter/ControlCenterGrid.qml`
- `pkgs/nixos-shell/src/services/AudioService.qml`
- Shared control QML file(s) under `pkgs/nixos-shell/src/modules/menus/` (e.g. preset chip strip & selectable device row)

**Tasks**:
1. Add the ADR-0016 "All controls" jump button to `FlyoutHeader.qml` across all Flyout Menus.
2. Adopt `FlyoutHeader.qml` in `NotificationsMenu.qml` and `ClockMenu.qml` (replacing hand-rolled headers and aligning tab styling with tonal `primaryContainer`).
3. Extract shared preset-chip strip and selectable node-row controls used by `AudioMenu.qml` and `BrightnessMenu.qml`.
4. Fold single-caller `WifiTelemetryCard.qml`, `WifiBandControls.qml`, and `WifiCredentialsPrompt.qml` back into `WifiMenu.qml` and remove `menus/wifi/`.
5. Split/rename `AudioService.setDefaultSink` so speaker (`setDefaultSink`) vs. microphone (`setDefaultSource`) intent is explicit, and update `AudioMenu.qml` accordingly.
6. Reuse `NetworkService` and `BluetoothService` status/glyph helpers in `ControlCenterGrid.qml` instead of re-deriving them inline.

- **Verify**: `quickshell-lint`, `quickshell-ipc`.
- **Commit**: `refactor(menus): unify FlyoutHeader, share controls, fold wifi sub-files, fix mic seam`

---

## Phase 5 — Separate pure capture math & chip primitive from `CaptureOverlay.qml`

**Files**:
- `pkgs/nixos-shell/src/modules/CaptureOverlay.qml`
- `pkgs/nixos-shell/src/services/internal/CaptureMath.js` (new)
- Compact shared toolbar chip QML module (new, e.g. under `pkgs/nixos-shell/src/modules/capture/` or `components/`)

**Tasks**:
1. Extract pure `hexByte`, `formatColor`, `findWindowAt`, selection rectangle clamping/normalization, and `hintText` helpers into `services/internal/CaptureMath.js`.
2. Extract one reusable toolbar-chip module to replace the 6 repeated chip blocks in `CaptureOverlay.qml`.
3. Add `node`-runnable unit tests for `CaptureMath.js`.

- **Verify**: `node` test for `CaptureMath.js`, `quickshell-lint`.
- **Commit**: `refactor(capture): extract pure CaptureMath helper and shared toolbar chip`

---

## Phase 6 — Deepen `checks/` & remove brittle hardcoded lists

**Files**:
- `checks/quickshell/lint.nix`
- `checks/theme-engine.nix`
- `checks/quickshell/` (wire `node` unit test check for `WallpaperMath.js` and `CaptureMath.js`)
- `checks/default.nix` (if a new check derivation is added)

**Tasks**:
1. Dynamically discover `modules/<subdir>` directories in `checks/quickshell/lint.nix` for both `verify_qmldir` and `qmllint -I` instead of duplicating the list twice (and remove the deleted `menus/wifi` entry).
2. Replace hardcoded `builtins.length ... == 13` assertions in `checks/theme-engine.nix` with structural invariants derived from `self.lib.state.targets`.
3. Ensure the `node` unit tests for `WallpaperMath.js` and `CaptureMath.js` run as part of `nix flake check`.

- **Verify**: `nix flake check` (or all affected check derivations: `eval-shell-style`, `theme-engine`, `quickshell-lint`, `quickshell-ipc`, `quickshell-style-config`, JS unit tests).
- **Commit**: `test(checks): derive check lists dynamically and run JS helper unit tests`
