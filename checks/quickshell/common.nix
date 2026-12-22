{
  lib,
  pkgs,
  pkgsWithOverlay,
  wallpaper,
}: let
  quickshellPkg = pkgsWithOverlay.quickshell;
  nixosShellPkg = pkgsWithOverlay.nixos-shell;
  shellRoot = "${nixosShellPkg}/share/nixos/shell";
  nativeBuildInputs = [
    quickshellPkg
    pkgsWithOverlay.nixos-theme
    pkgs.qt6.qtdeclarative
    pkgs.qt6.qt5compat
    pkgs.qt6.qtwayland
    pkgs.qt6.qtimageformats
    pkgs.jq
    pkgs.gnugrep
    pkgs.findutils
    pkgs.coreutils
  ];
  envPrelude = ''
    set -euo pipefail
    export HOME="$TMPDIR/home"
    export XDG_STATE_HOME="$TMPDIR/state"
    export XDG_RUNTIME_DIR="$TMPDIR/runtime"
    export LC_ALL="C.UTF-8"
    mkdir -p "$HOME" "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"
  '';
  seedWallpaperAndTheme = ''
    WALLPAPER_DIR="$TMPDIR/wallpapers"
    mkdir -p "$WALLPAPER_DIR"
    cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/01-alpha.png"
    cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/02-beta.png"
    ${pkgsWithOverlay.nixos-theme}/bin/nixos-theme "$WALLPAPER_DIR/01-alpha.png" dark tonal-spot
    COLORS_JSON="$XDG_STATE_HOME/nixos/generated/colors.json"
    test -s "$COLORS_JSON"
  '';
  cleanupHelper = ''
    qs_pid=""
    QS_LOG=""
    QS_PPD_LOG=""
    QS_BAR_LOG=""
    QS_CLIP_LOG=""
    cleanup() {
      rc=$?
      if [ "$rc" -ne 0 ] && [ -n "''${QS_LOG:-}" ] && [ -f "$QS_LOG" ]; then
        echo "--- Quickshell offscreen log ---" >&2
        cat "$QS_LOG" >&2
      fi
      if [ "$rc" -ne 0 ] && [ -n "''${QS_PPD_LOG:-}" ] && [ -f "$QS_PPD_LOG" ]; then
        echo "--- Quickshell ppd log ---" >&2
        cat "$QS_PPD_LOG" >&2
      fi
      if [ "$rc" -ne 0 ] && [ -n "''${QS_BAR_LOG:-}" ] && [ -f "$QS_BAR_LOG" ]; then
        echo "--- Quickshell bar log ---" >&2
        cat "$QS_BAR_LOG" >&2
      fi
      if [ "$rc" -ne 0 ] && [ -n "''${QS_CLIP_LOG:-}" ] && [ -f "$QS_CLIP_LOG" ]; then
        echo "--- Quickshell clipboard log ---" >&2
        cat "$QS_CLIP_LOG" >&2
      fi
      [ -n "''${qs_pid:-}" ] && kill "$qs_pid" 2>/dev/null || true
      [ -n "''${qs_pid:-}" ] && wait "$qs_pid" 2>/dev/null || true
    }
    trap cleanup EXIT
    qs_ipc() {
      env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
        HOME="$HOME" \
        XDG_STATE_HOME="$XDG_STATE_HOME" \
        XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
        LC_ALL="C.UTF-8" \
        QT_QPA_PLATFORM=offscreen \
        "${quickshellPkg}/bin/qs" ipc -p "${shellRoot}/shell.qml" call "$@"
    }
  '';
  mkCheck = name: body:
    pkgs.runCommand name {inherit nativeBuildInputs;} body;
in {
  inherit lib pkgs pkgsWithOverlay wallpaper quickshellPkg nixosShellPkg shellRoot nativeBuildInputs envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
}
