# Custom repo-native Quickshell Desktop Shell

We will build a clean, repo-native modular QML **Desktop Shell** (`services/`, `modules/`, `components/`) in a single `ShellRoot`, packaged in the **Declarative Layer** (`stdenv.mkDerivation` + `symlinkJoin` `quickshell` wrapper with `qt6.qtimageformats` / `qtwayland` / `qt5compat`) and re-themed live via a `Theme` singleton watching `matugen` **Runtime Layer** JSON with `FileView { watchChanges: true }`. Rather than delegating wallpaper rendering and locking to separate daemons, the shell owns `WlrLayer.Background` wallpaper rendering, all 8 core v1 surfaces (including `WlSessionLock` and ported `overview`), dynamic light/dark toggling, and MPRIS media controls, while keeping `hyprpolkitagent` for Polkit prompts and deferring cava, video wallpapers, and weather out of v1.

## Considered Options

- **Adapting `caelestia-dots/shell`**: Rejected because it replaces `matugen` with a Python `materialyoucolor` pipeline, compiles C++20 QML plugins against git-HEAD `quickshell`, and lacks a window overview.
- **Adapting `end-4/dots-hyprland` (Illogical Impulse)**: Rejected because NixOS ports require activation-time wipes/recopies of ~20 `~/.config` directories, a ~20-package Python `.venv` shim, and 14+ KDE/Qt6 modules.
- **Noctalia Shell**: Explicitly excluded by project constraints.
- **Forking `example/omanix/vendor/omanix-shell` wholesale**: Rejected to avoid carrying its third-party git-plugin host (`PluginRegistry.qml`), `OMANIX_PATH` coupling, and flat-key `colors.toml` model; proven UI primitives, `WlSessionLock`, and services are ported selectively instead.
- **External `awww`/`hyprpaper` and `hyprlock`**: Rejected for v1 so wallpaper transitions and lockscreen theming share the in-process `Theme` singleton without extra daemons or separate palette files.
