{
  lib,
  pkgs,
  pkgsWithOverlay,
  wallpaper,
}: let
  quickshellPkg = pkgsWithOverlay.quickshell;
  riceShellPkg = pkgsWithOverlay.rice-shell;
  shellRoot = "${riceShellPkg}/share/nixos-rice/shell";
in
  pkgs.runCommand "quickshell-qml" {
    nativeBuildInputs = [
      quickshellPkg
      pkgsWithOverlay.rice-theme
      pkgs.qt6.qtdeclarative
      pkgs.qt6.qt5compat
      pkgs.qt6.qtwayland
      pkgs.qt6.qtimageformats
      pkgs.jq
      pkgs.gnugrep
      pkgs.findutils
      pkgs.coreutils
    ];
  } ''
    set -euo pipefail

    # 1. Verify wrapped quickshell wrapper paths (qtimageformats, qtwayland, qt5compat)
    test -x "${quickshellPkg}/bin/quickshell"
    test -x "${quickshellPkg}/bin/qs"
    for bin in quickshell qs; do
      wrapper="${quickshellPkg}/bin/$bin"
      grep -q "${pkgs.qt6.qtimageformats}/lib/qt-6/plugins" "$wrapper"
      grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/plugins" "$wrapper"
      grep -q "${pkgs.qt6.qt5compat}/lib/qt-6/qml" "$wrapper"
      grep -q "${pkgs.qt6.qtwayland}/lib/qt-6/qml" "$wrapper"
    done

    # 2. Verify Desktop Shell package layout and absence of forbidden Omanix artifacts
    test -f "${shellRoot}/shell.qml"
    test -d "${shellRoot}/services"
    test -d "${shellRoot}/modules"
    test -d "${shellRoot}/components"
    for svc in Theme ShellState HyprlandService MediaService BatteryService SystemStatusService LauncherService WallpaperService OverviewService; do
      test -f "${shellRoot}/services/$svc.qml"
    done
    for mod in BackdropCanvas TopBar LauncherModal WallpaperPicker WindowOverview KeybindsModal; do
      test -f "${shellRoot}/modules/$mod.qml"
    done
    test ! -e "${shellRoot}/services/PluginRegistry.qml"

    if grep -rnE 'PluginRegistry|OMANIX_PATH|colors\.toml' "${shellRoot}"; then
      echo "FAIL: Forbidden Omanix legacy reference found in ${shellRoot}" >&2
      exit 1
    fi

    # Guard against QML on<Capital> reserved signal-handler property collisions
    if grep -rnE '\bproperty\s+[^;:\n]+\s+on[A-Z][A-Za-z0-9_]*\b' "${shellRoot}"; then
      echo "FAIL: Found QML property starting with on<Capital>" >&2
      exit 1
    fi

    # 3. Run qmllint across all QML files in the Desktop Shell package
    export HOME="$TMPDIR/home"
    export XDG_STATE_HOME="$TMPDIR/state"
    export XDG_RUNTIME_DIR="$TMPDIR/runtime"
    export LC_ALL="C.UTF-8"
    mkdir -p "$HOME" "$XDG_STATE_HOME" "$XDG_RUNTIME_DIR"

    mapfile -t qml_files < <(find "${shellRoot}" -name '*.qml' | sort)
    test "''${#qml_files[@]}" -gt 0

    lint_out="$(
      qmllint \
        --uncreatable-type disable \
        -I "${shellRoot}" \
        -I "${shellRoot}/services" \
        -I "${shellRoot}/modules" \
        -I "${shellRoot}/components" \
        -I "${pkgs.quickshell}/lib/qt-6/qml" \
        -I "${pkgs.qt6.qtdeclarative}/lib/qt-6/qml" \
        -I "${pkgs.qt6.qt5compat}/lib/qt-6/qml" \
        -I "${pkgs.qt6.qtwayland}/lib/qt-6/qml" \
        "''${qml_files[@]}" 2>&1
    )"
    if printf '%s\n' "$lint_out" | grep -qE '^(Warning|Error|Info):'; then
      printf '%s\n' "$lint_out" >&2
      echo "FAIL: qmllint reported diagnostics" >&2
      exit 1
    fi

    # 4. Seed Runtime Layer state via rice-theme and test offscreen ShellRoot load + IPC
    WALLPAPER_DIR="$TMPDIR/wallpapers"
    mkdir -p "$WALLPAPER_DIR"
    cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/01-alpha.png"
    cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/02-beta.png"

    ${pkgsWithOverlay.rice-theme}/bin/rice-theme "$WALLPAPER_DIR/01-alpha.png" dark tonal-spot
    COLORS_JSON="$XDG_STATE_HOME/nixos-rice/generated/colors.json"
    test -s "$COLORS_JSON"

    expected_wp="$(jq -r '.wallpaper' "$COLORS_JSON")"
    expected_primary="$(jq -r '.colors.primary' "$COLORS_JSON")"
    expected_fg_surface="$(jq -r '.colors.fgSurface' "$COLORS_JSON")"

    QS_LOG="$TMPDIR/quickshell-offscreen.log"
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
      HOME="$HOME" \
      XDG_STATE_HOME="$XDG_STATE_HOME" \
      XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
      RICE_THEME_BIN="${pkgsWithOverlay.rice-theme}/bin/rice-theme" \
      RICE_WALLPAPER_DIR="$WALLPAPER_DIR" \
      QT_QPA_PLATFORM=offscreen \
      "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_LOG" 2>&1 &
    qs_pid=$!

    cleanup() {
      rc=$?
      if [ "$rc" -ne 0 ] && [ -f "$QS_LOG" ]; then
        echo "--- Quickshell offscreen log ---" >&2
        cat "$QS_LOG" >&2
      fi
      kill "$qs_pid" 2>/dev/null || true
      wait "$qs_pid" 2>/dev/null || true
    }
    trap cleanup EXIT

    loaded=0
    for _ in $(seq 1 80); do
      if grep -q "INFO: Configuration Loaded" "$QS_LOG" 2>/dev/null; then
        loaded=1
        break
      fi
      if ! kill -0 "$qs_pid" 2>/dev/null; then
        break
      fi
      sleep 0.1
    done

    if [ "$loaded" -ne 1 ]; then
      echo "FAIL: Quickshell did not finish loading offscreen:" >&2
      cat "$QS_LOG" >&2
      exit 1
    fi

    # Exercise Theme and Shell IPC targets
    qs_ipc() {
      env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
        HOME="$HOME" \
        XDG_STATE_HOME="$XDG_STATE_HOME" \
        XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
        LC_ALL="C.UTF-8" \
        QT_QPA_PLATFORM=offscreen \
        "${quickshellPkg}/bin/qs" ipc -p "${shellRoot}/shell.qml" call "$@"
    }

    theme_status=""
    for _ in $(seq 1 40); do
      theme_status="$(qs_ipc theme status 2>/dev/null || true)"
      if printf '%s\n' "$theme_status" | jq -e '.reloadCount >= 1' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done

    printf '%s\n' "$theme_status" | jq -e \
      --arg wp "$expected_wp" \
      --arg primary "$expected_primary" \
      --arg fg "$expected_fg_surface" '
      .mode == "dark"
      and .scheme == "tonal-spot"
      and .activeWallpaper == $wp
      and (.primary | ascii_downcase) == ($primary | ascii_downcase)
      and (.fgSurface | ascii_downcase) == ($fg | ascii_downcase)
    ' >/dev/null || { echo "FAIL theme_status=$theme_status expected_wp=$expected_wp expected_primary=$expected_primary expected_fg=$expected_fg_surface" >&2; exit 1; }

    test "$(qs_ipc controlCenter toggle)" = "true"
    test "$(qs_ipc controlCenter toggle)" = "false"
    test "$(qs_ipc notifications toggle)" = "true"
    test "$(qs_ipc notifications toggleDnd)" = "true"
    test "$(qs_ipc launcher toggle)" = "true"
    test "$(qs_ipc launcher power)" = "true"
    test "$(qs_ipc launcher clipboard)" = "true"
    test "$(qs_ipc launcher emoji)" = "true"
    test "$(qs_ipc launcher close)" = "false"
    test "$(qs_ipc overview toggle)" = "true"
    test "$(qs_ipc overview close)" = "false"
    test "$(qs_ipc wallpaper toggle)" = "true"
    test "$(qs_ipc wallpaper close)" = "false"
    test "$(qs_ipc keybinds toggle)" = "true"
    test "$(qs_ipc keybinds close)" = "false"
    test "$(qs_ipc idle toggleStayAwake)" = "true"
    qs_ipc media status | jq -e 'has("hasMedia") and has("playing")' >/dev/null

    # Exercise WlSessionLock IPC & missing-PAM safety guard (offscreen without /etc/pam.d/rice-lock-password)
    lock_target_count="$(grep -rnE 'target:[[:space:]]*"lock"' "${shellRoot}" | wc -l)"
    test "$lock_target_count" -eq 1
    qs_ipc lock status | jq -e '
      has("locked") and has("secure")
      and .locked == false
      and .secure == false
      and .passwordPam == false
      and .fingerprint == false
    ' >/dev/null
    test "$(qs_ipc lock lock)" = "missing-pam"
    qs_ipc lock status | jq -e '.locked == false and .secure == false and .lastEvent == "lock-denied: missing-pam"' >/dev/null
    test "$(qs_ipc lock unlock)" = "ok"

    # Exercise live Theme Engine round-trip (toggleMode -> rice-theme -> FileView reload -> light palette)
    test "$(qs_ipc theme toggleMode)" = "light"
    light_status=""
    for _ in $(seq 1 60); do
      light_status="$(qs_ipc theme status 2>/dev/null || true)"
      if printf '%s\n' "$light_status" | jq -e '.reloadCount >= 2 and .mode == "light" and .isDarkMode == false and .runningTheme == false' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done
    expected_light_surface="$(jq -r '.colors.surface' "$COLORS_JSON")"
    printf '%s\n' "$light_status" | jq -e \
      --arg surf "$expected_light_surface" '
      .mode == "light"
      and .isDarkMode == false
      and .reloadCount >= 2
      and (.surface | ascii_downcase) == ($surf | ascii_downcase)
    ' >/dev/null

    # Exercise wallpaper next cycling via WallpaperService -> Theme.requestTheme
    test "$(qs_ipc wallpaper next)" = "ok"
    next_status=""
    expected_next_wp="$(readlink -f "$WALLPAPER_DIR/02-beta.png")"
    for _ in $(seq 1 60); do
      next_status="$(qs_ipc theme status 2>/dev/null || true)"
      if printf '%s\n' "$next_status" | jq -e --arg wp "$expected_next_wp" '.reloadCount >= 3 and .activeWallpaper == $wp and .runningTheme == false' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done
    printf '%s\n' "$next_status" | jq -e --arg wp "$expected_next_wp" '
      .activeWallpaper == $wp and .reloadCount >= 3
    ' >/dev/null || { echo "FAIL next_status=$next_status expected_next_wp=$expected_next_wp" >&2; exit 1; }

    # Ensure zero QML runtime errors or criticals in log (ignore expected sandbox missing daemons)
    if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
      | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
      echo "FAIL: QML errors detected in offscreen Quickshell log:" >&2
      cat "$QS_LOG" >&2
      exit 1
    fi

    touch "$out"
  ''
