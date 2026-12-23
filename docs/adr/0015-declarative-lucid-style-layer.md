# Declarative Dual-Style (`clean` / `lucid`) Layer inside `nixos-shell`

Amends [ADR-0003](0003-declarative-runtime-boundary-and-theme-engine.md) and [ADR-0009](0009-declarative-topbar-and-filled-icons.md).

We will port cherry-picked Lucid aesthetics and features natively into `pkgs/nixos-shell` behind a single top-level **Shell Style** switch (`shellStyle = "clean" | "lucid"`, defaulting to `"clean"`) and per-feature `lucid.*` toggles in `hosts/<host>/variables.nix`. Setting `shellStyle = "clean"` restores the current minimal **Desktop Shell** immediately, and all `shellStyle` and `lucid.*` flags are **hard-gated** by the **Declarative Layer** so `$XDG_STATE_HOME/nixos/settings.json` cannot shadow a switchback after rebuild.

- **Bar split**: `hosts/<host>/topbar.nix` continues owning item visibility (`show.*`), height, 24-hour clock, and workspace style (`dots` | `omanix`); `variables.nix` owns `shellStyle` and `lucid.bar` (`shape`: `islands` | `notches` | `full`, `position`: `top` | `bottom`, `joinedGroups`).
- **Look & motion**: Individually togglable bundled `Google Sans Flex` font (reverting to `Inter` in `clean`), damped Jelly spring motion, Material 3 Expressive shapes, and glass translucency.
- **Theme Engine**: Fixed palettes (`catppuccin-mocha`, `gruvbox`, `nightfox`, `nord`, `tokyo-night`) route through `nixos-theme` alongside `"matugen"`, keeping the **Desktop Shell**, Hyprland borders, terminals, GTK, Qt, Zen, `nixvim`, `tmux`, and the **Boot Console** color-matched.
- **Overlays**: Declarative `classic` | `grid` Control Centre layout; extended `LauncherModal` modes (`>`, `?`, `$`, `>theme`, `>wallpaper`, calculator); grouped notifications with inline replies/progress and notch OSD/toasts (no sounds); expressive M3 styling and spring motion on `WindowOverview` and `SessionScreen`.
- **Desktop Widgets**: 13 declaratively configured **Desktop Widget** types (`clock`, `calendar`, `weather`, `system`, `battery`, `progress`, `todo`, `timer`, `glance`, `thermals`, `network`, `shortcuts`, `search`).

Configuration reference and examples live in [docs/lucid-style.md](../lucid-style.md).

## Considered Options

- **Packaging upstream Lucid as a second selectable Quickshell binary**: Rejected because Lucid is a large Arch-oriented ecosystem; maintaining two shells would duplicate services, bypass `nixos-theme`, and lose `qmllint` and `flake` check guarantees.
- **Allowing `settings.json` to override `shellStyle` and `lucid.*` flags**: Rejected because stale runtime state would shadow a declarative rollback to `"clean"`.
- **Replacing `qylock` with Lucid's lockscreen / SDDM theme**: Rejected to preserve [ADR-0011](0011-qylock-login-and-lockscreen.md) and its Nix-patched concurrent `fprintd` fingerprint PAM support.
- **Porting Dock, live video wallpapers, Desktop icons, Interactive Edit mode, drag-and-drop CC editor, synthesized sounds, media/lyrics/cava widgets, or standalone apps (Lumen, Lens, LucidShot, custom pointer/icons, Polkit, KDE Connect, i18n, AOD)**: Explicitly excluded to keep the **Desktop Shell** minimal, declarative, and free of extra runtime dependencies (including `qt6.qtmultimedia`).
