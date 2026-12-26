# Omarchy Feature Port, Top Bar Overhaul & NixOS Reliability Polish

- **Parent Spec**: [#36](https://github.com/rezwanahmedratul/nixos/issues/36)
- **Domain Glossary**: [GLOSSARY.md](../../GLOSSARY.md) (adds **Clock Actions** and **Updates Menu**)
- **ADRs**: [ADR-0016](../adr/0016-single-shell-transparent-bar-and-flyouts.md) (amended), [ADR-0017](../adr/0017-declarative-only-shell-no-settings-window.md) (preserved strictly)

## Execution Graph

```mermaid
flowchart TD
    T1["#38 T1: Bug-Fix Sweep & Drift"]
    T14["#39 T14: System & Hardware Polish"]
    T15["#37 T15: Btrfs Swapfile + ZRAM + Hibernation"]

    T2["#46 T2: ADR-0016, Tooltips, Kbd Nav & reduceMotion"]
    T3["#45 T3: Clock Actions Cluster"]
    T4["#41 T4: Flake-Only Updates Menu"]
    T5["#44 T5: Notifications Overhaul"]

    T6["#50 T6: Bluetooth Flyout"]
    T7["#49 T7: Wi-Fi Flyout"]
    T8["#51 T8: Audio Flyout"]
    T9["#48 T9: Power, Clock, Weather & Night Light"]

    T10["#47 T10: Hyprland UX & Keybinds"]
    T11["#43 T11: External Display & Projector UX"]
    T12["#40 T12: Recording Hardening & QR Capture"]
    T13["#42 T13: DDC/CI, Reminders, LocalSend & Crash Watcher"]

    T1 --> T2
    T1 --> T3
    T1 --> T4
    T1 --> T5
    T1 --> T10
    T1 --> T11
    T1 --> T12
    T1 --> T13

    T2 --> T6
    T2 --> T7
    T2 --> T8
    T2 --> T9
    T14 -. "optional S0ix stats" .-> T9
```

## Phases & Tickets

### Phase 1 — Stabilization & Independent System Foundations
Start any of these immediately in a fresh session (zero open blockers):

| Ticket | Issue | Scope Summary |
| --- | --- | --- |
| T1 | [#38](https://github.com/rezwanahmedratul/nixos/issues/38) | Notification progress-bar & flags fix, multi-monitor toast expiry race, shell service bugs/races, dead `SUPER + COMMA` removal, `nixos-brightness` blur layer, `checks/hyprland-lua.nix` drift, `firefly` → `zbook` doc cleanup |
| T14 | [#39](https://github.com/rezwanahmedratul/nixos/issues/39) | `systemd-oomd` app-slice protection, `gvfsd-fuse` sleep hook, S0ix sleep stats, smart AC/external-display lid policy, remembered AC/battery power profiles, software-render auto-fallback, rate-limited SSH, profile-gated NVIDIA/ASUS hibernate hooks |
| T15 | [#37](https://github.com/rezwanahmedratul/nixos/issues/37) | Declarative `nixos.swap.hibernation` module: ZRAM (`priority = 100`) + CoW-disabled `20G` btrfs `/swap/swapfile` (`priority = 10`, `vm.swappiness = 100`, `vm.page-cluster = 0`) for both RAM shortage spillover and hibernation, plus one-time setup helper script & `zbook` wiring |

### Phase 2 — Core Shell Foundations & Notifications (after T1)

| Ticket | Issue | Scope Summary |
| --- | --- | --- |
| T2 | [#46](https://github.com/rezwanahmedratul/nixos/issues/46) | Amended **ADR-0016** right-click quick-toggles & middle-click shortcuts, Control Center triggers (Clock/Launcher right-click + subtle flyout header icon + keybind/IPC), active-flyout anchor indicator, tooltips, shared keyboard nav helper, `desktopShell.reduceMotion` |
| T3 | [#45](https://github.com/rezwanahmedratul/nixos/issues/45) | Hover-reveal **Clock Actions** cluster left of clock (`bar.show.clockActions`, `bar.clockActions = ["screenshot" "record" "warp" "lidGuard"]`); active states stay subtly visible |
| T4 | [#41](https://github.com/rezwanahmedratul/nixos/issues/41) | Flake-only **Updates Menu** right of clock (`bar.show.updates`): non-destructive temp-lockfile diff every 6h + manual check, terminal-held-open buttons for `nixcli update`, `rebuild`, `rebuild-boot`, `cleanup` |
| T5 | [#44](https://github.com/rezwanahmedratul/nixos/issues/44) | Stacked per-app toast decks, fullscreen suppression (presentation-safe), markup/security parsing, dedup & `replaces_id`, persistent DND, keyboard toast mode (`SUPER + CTRL + COMMA`), OTP copy button (`--sensitive`, 60s clear) |

### Phase 3 — Top Bar Flyout Menu Overhauls (after T2)

| Ticket | Issue | Scope Summary |
| --- | --- | --- |
| T6 | [#50](https://github.com/rezwanahmedratul/nixos/issues/50) | Bluetooth: explicit Pair/Unpair/Forget/Trust buttons, auto-trust, rfkill persistence, discovery retry + multi-monitor handoff, 20s pending/error feedback, auto PipeWire sink switch, primitive snapshots, duplicate grouping, scrollable list (QCY preserved) |
| T7 | [#49](https://github.com/rezwanahmedratul/nixos/issues/49) | Wi-Fi: captive portal sign-in, wrong-password reprompt with held rows, hidden SSIDs, active-AP fallback, UUID forget, QR share icon on active card, DNS switcher + Speed test collapsed under `Advanced` |
| T8 | [#51](https://github.com/rezwanahmedratul/nixos/issues/51) | Audio: 150% amp parity + notches, live `PwNodePeakMonitor` mic meter, `PwObjectTracker` on all sinks/sources, primitive snapshots, MPRIS stream labels, persistent Output/Input headers |
| T9 | [#48](https://github.com/rezwanahmedratul/nixos/issues/48) | PowerMenu (24h chart, 10% alert, `chargeRateFresh`, optional S0ix readout from T14), ClockMenu (ISO weeks, arrow/scroll nav, week-start toggle), WeatherPopup (retries, network-regain refresh, 4-day forecast), Night Light (`hyprsunset`) |

### Phase 4 — Hyprland UX, Presentation Mode & Desktop Utilities (after T1)

| Ticket | Issue | Scope Summary |
| --- | --- | --- |
| T10 | [#47](https://github.com/rezwanahmedratul/nixos/issues/47) | `ALT+SHIFT+TAB` `alter_zorder("bottom")`, `vrr = 0`, `sync_gsettings_theme = false`, `cm_auto_hdr = 0`, silenced bell, `monitorAdded` off, non-Latin KB guard, `XF86PowerOff` unlocked, tighter ANR, app rules, extra media keys, collision-free binds (`SUPER + BACKSLASH`, `SUPER + CTRL + Z`, `SUPER + SHIFT + BACKSPACE`) |
| T11 | [#43](https://github.com/rezwanahmedratul/nixos/issues/43) | EDID-based per-monitor workspace blocks (auto-merge/restore) + `XF86Display` / `SUPER + SHIFT + P` Mirror/Extend presentation toggle with OSD feedback |
| T12 | [#40](https://github.com/rezwanahmedratul/nixos/issues/40) | Hardened screen recording (sysfs PCI check, >4K cap, `wf-recorder` fallback, pop mute + `loudnorm` + 48 kHz, `flock` cancel) + sensitive QR capture (`SUPER + SHIFT + O`, `--sensitive`) |
| T13 | [#42](https://github.com/rezwanahmedratul/nixos/issues/42) | Focused-monitor DDC/CI brightness, `systemd-run` reminders (`nixcli reminder` + bar indicator), LocalSend quick-share helper, `coredumpctl` crash-notification watcher |

## Collision-Free Keymap Reference

| Action | Binding | Notes |
| --- | --- | --- |
| Layout cycling (`dwindle` / `floating` / `scrolling`) | `SUPER + BACKSLASH` | Avoids Vi `SUPER + L` |
| Mirror / Extend presentation toggle | `XF86Display`, `SUPER + SHIFT + P` | Avoids `SUPER + P` (Pseudo Tile) |
| Screen zoom | `SUPER + CTRL + Z` | Free |
| Gaps toggle | `SUPER + SHIFT + BACKSPACE` | Free |
| Keyboard toast mode | `SUPER + CTRL + COMMA` | Replaces dead `SUPER + COMMA` workflow |
| Sensitive QR capture | `SUPER + SHIFT + O` | Free |
| Universal clipboard (`SUPER + A/C/X/V`) | **Skipped** | Preserves `SUPER + C` (Control Center) & `SUPER + X` (Close Window) |

## Verification Seams

All tickets verify through the repo's six existing seams:
1. `evalChecks` (`checks/eval/`) — Nix option schemas, defaults, serialization, and host configs (`zbook`, `vm`, `nixos-vm`).
2. `hyprland-lua` (`checks/hyprland-lua.nix`) — Lua harness across 4 GPU profiles (`vm`, `physical`, `nvidia`, `hybrid`).
3. `quickshell-js-tests` (`checks/js/test-*.js`) — Node unit tests for pure extracted JS helpers.
4. `quickshell-*` (`checks/quickshell/*.nix`) — `lint`, `ipc`, `style-config`, `ppd-todo`, `clipboard`.
5. `runtime-wiring` & `formatting` (`alejandra --check`).
6. `vm-test` (`checks/vm-test.nix`) — QEMU integration check for systemd slices, ZRAM, sleep hooks, and session packages.

## Out of Scope

- Pillar F (theming extras: `btop`/`fcitx5`/AI CLI/`qtengine` templates, static cursor/icon generators, ASCII screensaver).
- Pillar G (standalone LD_PRELOAD idle-spawn test, theme-switch budget test, headless compositor runner).
- Tailscale, AirPods, FIDO2 PAM/TPM SSH agent, battery charge-limit thresholds, portrait webcam overlay.
- Runtime Settings window, mutable `shell.json`, drag-to-reorder bar widgets, or full monitor layout GUI (**ADR-0017**).
- `git fetch` commit behind-count checks inside **Updates Menu** (flake-only).
