{
  lib,
  pkgs,
  pkgsWithOverlay,
  wallpaper,
}: let
  quickshellPkg = pkgsWithOverlay.quickshell;
  nixosShellPkg = pkgsWithOverlay.nixos-shell;
  shellRoot = "${nixosShellPkg}/share/nixos-desktop/shell";
in
  pkgs.runCommand "quickshell-qml" {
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
        for svc in Theme BarService ShellState LockService HyprlandService MediaService BatteryService PowerProfileService BrightnessService BluetoothService NotificationService SystemStatusService OsdService LauncherService WallpaperService OverviewService TodoService PomodoroService SettingsService WeatherService OskService; do
          test -f "${shellRoot}/services/$svc.qml"
        done
        for mod in BackdropCanvas LockView TopBar WeatherPopup OnScreenKeyboard SettingsWindow MediaControls NotificationToasts OsdOverlay KeybindsModal ReloadPopup SessionScreen \
          controlcenter/ControlCenter controlcenter/CalendarSection controlcenter/PomodoroSection controlcenter/TodoSection controlcenter/VolumeMixerSection \
          launcher/LauncherModal wallpaper/WallpaperPicker overview/WindowOverview; do
          test -f "${shellRoot}/modules/$mod.qml"
        done
        test ! -e "${shellRoot}/modules/ScreenCorners.qml"
        test -f "${shellRoot}/components/MaterialSymbol.qml"
        for subdir in controlcenter launcher wallpaper overview; do
          test -d "${shellRoot}/modules/$subdir"
          test -f "${shellRoot}/modules/$subdir/qmldir"
          test -n "$(find "${shellRoot}/modules/$subdir" -maxdepth 1 -name '*.qml' -print -quit)"
        done
        test -f "${shellRoot}/services/internal/ThemePalette.js"
        test -f "${shellRoot}/services/internal/LockSystemBridge.qml"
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
            -I "${shellRoot}/services/internal" \
            -I "${shellRoot}/modules" \
            -I "${shellRoot}/modules/controlcenter" \
            -I "${shellRoot}/modules/launcher" \
            -I "${shellRoot}/modules/wallpaper" \
            -I "${shellRoot}/modules/overview" \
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

        # 4. Seed Runtime Layer state via nixos-theme and test offscreen ShellRoot load + IPC
        WALLPAPER_DIR="$TMPDIR/wallpapers"
        mkdir -p "$WALLPAPER_DIR"
        cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/01-alpha.png"
        cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/02-beta.png"

        ${pkgsWithOverlay.nixos-theme}/bin/nixos-theme "$WALLPAPER_DIR/01-alpha.png" dark tonal-spot
        COLORS_JSON="$XDG_STATE_HOME/nixos-desktop/generated/colors.json"
        test -s "$COLORS_JSON"

        expected_wp="$(jq -r '.wallpaper' "$COLORS_JSON")"
        expected_primary="$(jq -r '.colors.primary' "$COLORS_JSON")"
        expected_fg_surface="$(jq -r '.colors.fgSurface' "$COLORS_JSON")"
        expected_surface_tint="$(jq -r '.colors.surfaceTint' "$COLORS_JSON")"
        expected_success="$(jq -r '.colors.success' "$COLORS_JSON")"
        expected_primary_fixed="$(jq -r '.colors.primaryFixed' "$COLORS_JSON")"

        QS_LOG="$TMPDIR/quickshell-offscreen.log"
        env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
          HOME="$HOME" \
          XDG_STATE_HOME="$XDG_STATE_HOME" \
          XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
          NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
          NIXOS_WALLPAPER_DIR="$WALLPAPER_DIR" \
          QT_QPA_PLATFORM=offscreen \
          "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_LOG" 2>&1 &
        qs_pid=$!

        cleanup() {
          rc=$?
          if [ "$rc" -ne 0 ] && [ -f "$QS_LOG" ]; then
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
          --arg fg "$expected_fg_surface" \
          --arg tint "$expected_surface_tint" \
          --arg success "$expected_success" \
          --arg pfixed "$expected_primary_fixed" '
          .mode == "dark"
          and .scheme == "tonal-spot"
          and .activeWallpaper == $wp
          and (.primary | ascii_downcase) == ($primary | ascii_downcase)
          and (.fgSurface | ascii_downcase) == ($fg | ascii_downcase)
          and (.surfaceTint | ascii_downcase) == ($tint | ascii_downcase)
          and (.success | ascii_downcase) == ($success | ascii_downcase)
          and (.primaryFixed | ascii_downcase) == ($pfixed | ascii_downcase)
          and has("fgSuccess")
          and has("successContainer")
          and has("fgSuccessContainer")
          and has("secondaryFixed")
          and has("tertiaryFixed")
          and has("layer0")
          and has("layer1")
          and has("layer2")
          and has("layer3")
          and (.wallpaperVibrancy | type == "number")
          and (.backgroundTransparency | type == "number")
          and (.contentTransparency | type == "number")
        ' >/dev/null || { echo "FAIL theme_status=$theme_status expected_wp=$expected_wp expected_primary=$expected_primary expected_fg=$expected_fg_surface" >&2; exit 1; }

        test "$(qs_ipc controlCenter toggle)" = "true"
        test "$(qs_ipc controlCenter toggle)" = "false"

        # Exercise BarService IPC & state.json persistence (preserving theme keys)
        STATE_JSON="$XDG_STATE_HOME/nixos-desktop/state.json"
        bar_status="$(qs_ipc bar status)"
        printf '%s\n' "$bar_status" | jq -e \
          --arg state_path "$STATE_JSON" '
          .transparent == false
          and .declarativeDefault == false
          and .hasOverride == false
          and .statePath == $state_path
        ' >/dev/null || { echo "FAIL initial bar_status=$bar_status" >&2; exit 1; }

        test "$(qs_ipc bar toggleTransparent)" = "true"
        qs_ipc bar status | jq -e '.transparent == true and .hasOverride == true' >/dev/null
        persisted=0
        for _ in $(seq 1 40); do
          if jq -e '.barTransparent == true and has("wallpaper") and has("mode") and has("scheme")' "$STATE_JSON" >/dev/null 2>&1; then
            persisted=1
            break
          fi
          sleep 0.1
        done
        test "$persisted" -eq 1 || { echo "FAIL state.json after toggleTransparent: $(cat "$STATE_JSON")" >&2; exit 1; }

        test "$(qs_ipc bar setTransparent false)" = "false"
        qs_ipc bar status | jq -e '.transparent == false and .hasOverride == true' >/dev/null
        persisted=0
        for _ in $(seq 1 40); do
          if jq -e '.barTransparent == false and has("wallpaper") and has("mode") and has("scheme")' "$STATE_JSON" >/dev/null 2>&1; then
            persisted=1
            break
          fi
          sleep 0.1
        done
        test "$persisted" -eq 1 || { echo "FAIL state.json after setTransparent false: $(cat "$STATE_JSON")" >&2; exit 1; }

        test "$(qs_ipc bar setTransparent true)" = "true"
        persisted=0
        for _ in $(seq 1 40); do
          if jq -e '.barTransparent == true' "$STATE_JSON" >/dev/null 2>&1; then
            persisted=1
            break
          fi
          sleep 0.1
        done
        test "$persisted" -eq 1 || { echo "FAIL state.json after setTransparent true: $(cat "$STATE_JSON")" >&2; exit 1; }
        test "$(qs_ipc notifications toggle)" = "true"
        test "$(qs_ipc notifications toggleDnd)" = "true"
        test "$(qs_ipc notifications toggleDnd)" = "false"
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
        test "$(qs_ipc session toggle)" = "true"
        test "$(qs_ipc session toggle)" = "false"
        test "$(qs_ipc session open)" = "true"
        test "$(qs_ipc session close)" = "false"
        # Verify mutual exclusion with launcher and controlCenter via closeTransientPopups
        test "$(qs_ipc controlCenter open)" = "true"
        test "$(qs_ipc session open)" = "true"
        test "$(qs_ipc controlCenter toggle)" = "true"
        test "$(qs_ipc session toggle)" = "true"
        test "$(qs_ipc launcher toggle)" = "true"
        test "$(qs_ipc session open)" = "true"
        test "$(qs_ipc launcher toggle)" = "true"
        test "$(qs_ipc session toggle)" = "true"
        test "$(qs_ipc launcher close)" = "false"
        test "$(qs_ipc session close)" = "false"
        test "$(qs_ipc idle toggleStayAwake)" = "true"
        qs_ipc idle status | jq -e '.stayAwake == true' >/dev/null
        test "$(qs_ipc idle toggleStayAwake)" = "false"
        qs_ipc idle status | jq -e '.stayAwake == false' >/dev/null
        qs_ipc media status | jq -e '
          has("open") and .open == false
          and has("hasMedia") and has("playing")
          and has("playerCount") and has("selectedPlayerIndex")
          and has("position") and has("length") and has("canSeek")
        ' >/dev/null
        test "$(qs_ipc media toggle)" = "true"
        qs_ipc media status | jq -e '.open == true' >/dev/null
        test "$(qs_ipc media toggle)" = "false"
        qs_ipc media status | jq -e '.open == false' >/dev/null
        test "$(qs_ipc media open)" = "true"
        qs_ipc media status | jq -e '.open == true' >/dev/null
        test "$(qs_ipc media close)" = "false"
        qs_ipc media status | jq -e '.open == false' >/dev/null
        # Verify media popup mutual exclusion with controlCenter, session, and launcher
        test "$(qs_ipc controlCenter open)" = "true"
        test "$(qs_ipc media open)" = "true"
        qs_ipc media status | jq -e '.open == true' >/dev/null
        test "$(qs_ipc controlCenter toggle)" = "true"
        qs_ipc media status | jq -e '.open == false' >/dev/null
        test "$(qs_ipc session open)" = "true"
        test "$(qs_ipc media open)" = "true"
        qs_ipc media status | jq -e '.open == true' >/dev/null
        test "$(qs_ipc session toggle)" = "true"
        qs_ipc media status | jq -e '.open == false' >/dev/null
        test "$(qs_ipc launcher toggle)" = "true"
        test "$(qs_ipc media open)" = "true"
        qs_ipc media status | jq -e '.open == true' >/dev/null
        test "$(qs_ipc launcher toggle)" = "true"
        qs_ipc media status | jq -e '.open == false' >/dev/null
        test "$(qs_ipc launcher close)" = "false"
        test "$(qs_ipc controlCenter close)" = "false"
        test "$(qs_ipc session close)" = "false"
        test "$(qs_ipc media close)" = "false"

        # Exercise WlSessionLock IPC & missing-PAM safety guard (offscreen without /etc/pam.d/nixos-lock-password)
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

        # Verify only LockService mutates ShellState.lockActive and LauncherService delegates lock to LockService.beginLock()
        non_lock_mutators="$(grep -rnE 'ShellState\.lockActive[[:space:]]*=' "${shellRoot}" | grep -v '/LockService\.qml:' || true)"
        if [ -n "$non_lock_mutators" ]; then
          echo "FAIL: ShellState.lockActive must only be written by LockService.qml:" >&2
          printf '%s\n' "$non_lock_mutators" >&2
          exit 1
        fi
        grep -q 'LockService\.beginLock()' "${shellRoot}/services/LauncherService.qml"

        LAUNCHER_TEST_LOG="$TMPDIR/launcher-lock-test.log"
        cat > "$TMPDIR/launcher-lock-test.qml" <<EOF
    import QtQuick
    import Quickshell
    import "file://${shellRoot}/services" as Services

    ShellRoot {
      Component.onCompleted: {
        const res = Services.LauncherService.executePowerAction({ id: "lock" })
        console.log("LAUNCHER_LOCK_RESULT=" + JSON.stringify({
          res: res,
          lastEvent: Services.LockService.lastEvent,
          lockActive: Services.ShellState.lockActive
        }))
      }
    }
    EOF
        env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
          HOME="$HOME" \
          XDG_STATE_HOME="$XDG_STATE_HOME" \
          XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
          QT_QPA_PLATFORM=offscreen \
          "${quickshellPkg}/bin/quickshell" --no-color -p "$TMPDIR/launcher-lock-test.qml" >"$LAUNCHER_TEST_LOG" 2>&1 &
        lt_pid=$!
        launcher_lock_json=""
        for _ in $(seq 1 50); do
          launcher_lock_json="$(grep 'LAUNCHER_LOCK_RESULT=' "$LAUNCHER_TEST_LOG" 2>/dev/null | sed 's/.*LAUNCHER_LOCK_RESULT=//' | head -n1 || true)"
          if [ -n "$launcher_lock_json" ] || ! kill -0 "$lt_pid" 2>/dev/null; then
            break
          fi
          sleep 0.1
        done
        kill "$lt_pid" 2>/dev/null || true
        wait "$lt_pid" 2>/dev/null || true
        if [ -z "$launcher_lock_json" ]; then
          echo "FAIL: LAUNCHER_LOCK_RESULT missing from launcher-lock-test.log:" >&2
          cat "$LAUNCHER_TEST_LOG" >&2
          exit 1
        fi
        printf '%s\n' "$launcher_lock_json" | jq -e '
          .res == false
          and .lastEvent == "lock-denied: missing-pam"
          and .lockActive == false
        ' >/dev/null || { echo "FAIL launcher_lock_json=$launcher_lock_json" >&2; cat "$LAUNCHER_TEST_LOG" >&2; exit 1; }

        # Exercise NotificationService (history, toast creation, DND toast suppression, dismiss/clear)
        qs_ipc notifications status | jq -e '.historyCount == 0 and .toastCount == 0 and .dnd == false' >/dev/null
        nid1="$(qs_ipc notifications push "Test Title" "Hello body" "test-app")"
        test "$nid1" -ge 1
        qs_ipc notifications status | jq -e '.historyCount == 1 and .toastCount == 1' >/dev/null
        test "$(qs_ipc notifications toggleDnd)" = "true"
        nid2="$(qs_ipc notifications push "DND Title" "Suppressed toast" "chat-app")"
        test "$nid2" -gt "$nid1"
        qs_ipc notifications status | jq -e '.dnd == true and .historyCount == 2 and .toastCount == 1' >/dev/null
        test "$(qs_ipc notifications dismissAll)" = "ok"
        qs_ipc notifications status | jq -e '.historyCount == 2 and .toastCount == 0' >/dev/null
        test "$(qs_ipc notifications clear)" = "ok"
        qs_ipc notifications status | jq -e '.historyCount == 0 and .toastCount == 0' >/dev/null
        test "$(qs_ipc notifications toggleDnd)" = "false"

        # Exercise OsdService IPC (volume, brightness, CapsLock, close)
        test "$(qs_ipc osd showVolume)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "volume"' >/dev/null
        test "$(qs_ipc osd showBrightness)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "brightness"' >/dev/null
        test "$(qs_ipc osd setCapsLock on)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "capslock" and .capsLockOn == true' >/dev/null
        test "$(qs_ipc osd setCapsLock off)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "capslock" and .capsLockOn == false' >/dev/null
        test "$(qs_ipc osd showCapsLock)" = "ok"
        test "$(qs_ipc osd close)" = "ok"
        qs_ipc osd status | jq -e '.active == false' >/dev/null

        # Verify Clipboard IPC degrades cleanly when cliphist is missing
        test "$(qs_ipc clipboard refresh)" = "ok"
        clip_missing=""
        for _ in $(seq 1 40); do
          clip_missing="$(qs_ipc clipboard status 2>/dev/null || true)"
          if printf '%s\n' "$clip_missing" | jq -e '.loading == false and .error != ""' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$clip_missing" | jq -e '
          .count == 0
          and .imageCount == 0
          and .loading == false
          and .error == "Clipboard history unavailable"
          and (.thumbDir | endswith("/nixos-desktop/cliphist-thumbs"))
          and (.items | length == 0)
        ' >/dev/null || { echo "FAIL clip_missing=$clip_missing" >&2; exit 1; }

        # Exercise PomodoroService IPC
        qs_ipc pomodoro status | jq -e '
          .mode == "focus"
          and .running == false
          and .durationSeconds == 1500
          and .remainingSeconds == 1500
          and .completedSessions == 0
          and .formattedTime == "25:00"
        ' >/dev/null
        test "$(qs_ipc pomodoro setMode invalid)" = "false"
        test "$(qs_ipc pomodoro setMode shortBreak)" = "true"
        qs_ipc pomodoro status | jq -e '
          .mode == "shortBreak"
          and .running == false
          and .durationSeconds == 300
          and .remainingSeconds == 300
          and .formattedTime == "05:00"
        ' >/dev/null
        test "$(qs_ipc pomodoro start)" = "true"
        qs_ipc pomodoro status | jq -e '.running == true' >/dev/null
        test "$(qs_ipc pomodoro pause)" = "true"
        qs_ipc pomodoro status | jq -e '.running == false' >/dev/null
        test "$(qs_ipc pomodoro toggle)" = "true"
        qs_ipc pomodoro status | jq -e '.running == true' >/dev/null
        test "$(qs_ipc pomodoro reset)" = "true"
        qs_ipc pomodoro status | jq -e '
          .running == false
          and .mode == "shortBreak"
          and .remainingSeconds == 300
          and .formattedTime == "05:00"
        ' >/dev/null
        test "$(qs_ipc pomodoro setMode longBreak)" = "true"
        qs_ipc pomodoro status | jq -e '.mode == "longBreak" and .durationSeconds == 900 and .formattedTime == "15:00"' >/dev/null
        test "$(qs_ipc pomodoro setMode focus)" = "true"

        # Exercise TodoService IPC (missing file -> add -> toggle -> remove -> clearDone -> persistence)
        TODO_JSON="$XDG_STATE_HOME/nixos-desktop/todo.json"
        test ! -e "$TODO_JSON"
        qs_ipc todo status | jq -e --arg p "$TODO_JSON" '
          .path == $p
          and .count == 0
          and .pendingCount == 0
          and .doneCount == 0
          and (.items | length == 0)
        ' >/dev/null
        test "$(qs_ipc todo add "   ")" = "-1"
        tid1="$(qs_ipc todo add "Buy milk")"
        tid2="$(qs_ipc todo add "Write docs")"
        tid3="$(qs_ipc todo add "Temp task")"
        test "$tid1" -ge 1
        test "$tid2" -gt "$tid1"
        test "$tid3" -gt "$tid2"
        qs_ipc todo status | jq -e '.count == 3 and .pendingCount == 3 and .doneCount == 0' >/dev/null
        test "$(qs_ipc todo toggle 9999)" = "false"
        test "$(qs_ipc todo toggle "$tid1")" = "true"
        qs_ipc todo status | jq -e '.count == 3 and .pendingCount == 2 and .doneCount == 1' >/dev/null
        test "$(qs_ipc todo remove 9999)" = "false"
        test "$(qs_ipc todo remove "$tid3")" = "true"
        qs_ipc todo status | jq -e '.count == 2 and .pendingCount == 1 and .doneCount == 1' >/dev/null
        test "$(qs_ipc todo clearDone)" = "1"
        qs_ipc todo status | jq -e --argjson id "$tid2" '
          .count == 1
          and .pendingCount == 1
          and .doneCount == 0
          and .items[0].id == $id
          and .items[0].text == "Write docs"
          and .items[0].done == false
        ' >/dev/null

        todo_persisted=0
        for _ in $(seq 1 40); do
          if [ -s "$TODO_JSON" ] && jq -e --argjson id "$tid2" '.items | length == 1 and .[0].id == $id and .[0].text == "Write docs" and .[0].done == false' "$TODO_JSON" >/dev/null 2>&1; then
            todo_persisted=1
            break
          fi
          sleep 0.1
        done
        test "$todo_persisted" -eq 1 || { echo "FAIL todo.json did not persist cleanly: $(cat "$TODO_JSON" 2>/dev/null || true)" >&2; exit 1; }

        # Verify PowerProfileService is gated off when NIXOS_POWER_BACKEND != "ppd"
        qs_ipc powerProfile status | jq -e '.enabled == false and (.profiles | length == 0)' >/dev/null
        test "$(qs_ipc powerProfile set balanced)" = "disabled"

        # Exercise live Theme Engine round-trip (toggleMode -> nixos-theme -> FileView reload -> light palette)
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

        # Verify nixos-theme runs preserved barTransparent in state.json
        jq -e '.barTransparent == true' "$STATE_JSON" >/dev/null || { echo "FAIL nixos-theme clobbered barTransparent: $(cat "$STATE_JSON")" >&2; exit 1; }
        qs_ipc bar status | jq -e '.transparent == true and .hasOverride == true' >/dev/null

        # Exercise Settings, Weather, and OSK IPC handlers (including reset restoring declarative bar default)
        qs_ipc settings status | jq -e '.borderSize == 0 and .rounding == 12 and .gapsIn == 4 and .gapsOut == 4 and .open == false' >/dev/null
        test "$(qs_ipc settings toggle)" = "true"
        test "$(qs_ipc settings set rounding 16)" = "ok"
        qs_ipc settings status | jq -e '.rounding == 16 and .hasOverrides == true' >/dev/null
        test "$(qs_ipc settings reset)" = "ok"
        qs_ipc settings status | jq -e '.rounding == 12 and .hasOverrides == false' >/dev/null
        qs_ipc bar status | jq -e '.transparent == false' >/dev/null
        test "$(qs_ipc settings close)" = "false"
        test "$(qs_ipc weather toggle)" = "true"
        test "$(qs_ipc weather close)" = "false"
        qs_ipc weatherData status | jq -e 'has("hasData") and has("icon") and has("temp")' >/dev/null
        test "$(qs_ipc osk toggle)" = "true"
        test "$(qs_ipc osk close)" = "false"

        # Ensure zero QML runtime errors or criticals in log (ignore expected sandbox missing daemons)
        if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
          | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
          echo "FAIL: QML errors detected in offscreen Quickshell log:" >&2
          cat "$QS_LOG" >&2
          exit 1
        fi

        # 5. Verify PowerProfileService enables powerprofilesctl ONLY when NIXOS_POWER_BACKEND == "ppd"
        kill "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true

        PPD_STATE="$TMPDIR/ppd-active-profile"
        printf 'balanced\n' > "$PPD_STATE"
        MOCK_PPD="$TMPDIR/mock-powerprofilesctl"
        cat > "$MOCK_PPD" <<'EOF'
    #!__BASH_BIN__
    set -euo pipefail
    state_file="__PPD_STATE__"
    active="$(cat "$state_file")"
    case "''${1:-}" in
      list)
        for p in power-saver balanced performance; do
          if [ "$p" = "$active" ]; then
            printf '* %s:\n' "$p"
          else
            printf '  %s:\n' "$p"
          fi
        done
        ;;
      get)
        printf '%s\n' "$active"
        ;;
      set)
        printf '%s\n' "$2" > "$state_file"
        ;;
      *)
        exit 1
        ;;
    esac
    EOF
        sed -i -e "s|__BASH_BIN__|${pkgs.bash}/bin/bash|g" -e "s|__PPD_STATE__|$PPD_STATE|g" "$MOCK_PPD"
        chmod +x "$MOCK_PPD"

        QS_PPD_LOG="$TMPDIR/quickshell-ppd.log"
        env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
          HOME="$HOME" \
          XDG_STATE_HOME="$XDG_STATE_HOME" \
          XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
          NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
          NIXOS_POWER_BACKEND="ppd" \
          NIXOS_POWERPROFILESCTL_BIN="$MOCK_PPD" \
          QT_QPA_PLATFORM=offscreen \
          "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_PPD_LOG" 2>&1 &
        qs_pid=$!

        loaded=0
        for _ in $(seq 1 80); do
          if grep -q "INFO: Configuration Loaded" "$QS_PPD_LOG" 2>/dev/null; then
            loaded=1
            break
          fi
          if ! kill -0 "$qs_pid" 2>/dev/null; then
            break
          fi
          sleep 0.1
        done
        test "$loaded" -eq 1

        ppd_status=""
        for _ in $(seq 1 40); do
          ppd_status="$(qs_ipc powerProfile status 2>/dev/null || true)"
          if printf '%s\n' "$ppd_status" | jq -e '.enabled == true and (.profiles | length == 3) and .activeProfile == "balanced"' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$ppd_status" | jq -e '.enabled == true and .activeProfile == "balanced" and (.profiles == ["power-saver", "balanced", "performance"])' >/dev/null
        test "$(qs_ipc powerProfile set performance)" = "ok"

        ppd_after=""
        for _ in $(seq 1 40); do
          ppd_after="$(qs_ipc powerProfile status 2>/dev/null || true)"
          if printf '%s\n' "$ppd_after" | jq -e '.activeProfile == "performance" and .busy == false' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$ppd_after" | jq -e '.activeProfile == "performance"' >/dev/null
        test "$(cat "$PPD_STATE")" = "performance"

        # Verify TodoService persisted task across Quickshell restart and degrades cleanly on corrupt JSON
        todo_after_restart=""
        for _ in $(seq 1 40); do
          todo_after_restart="$(qs_ipc todo status 2>/dev/null || true)"
          if printf '%s\n' "$todo_after_restart" | jq -e '.count == 1 and .items[0].text == "Write docs" and .lastError == ""' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$todo_after_restart" | jq -e '
          .count == 1
          and .pendingCount == 1
          and .doneCount == 0
          and .items[0].text == "Write docs"
          and .lastError == ""
        ' >/dev/null || { echo "FAIL todo_after_restart=$todo_after_restart" >&2; exit 1; }

        printf '{corrupt json!!!' > "$TODO_JSON"
        qs_ipc todo reload >/dev/null
        todo_corrupt=""
        for _ in $(seq 1 40); do
          todo_corrupt="$(qs_ipc todo status 2>/dev/null || true)"
          if printf '%s\n' "$todo_corrupt" | jq -e '.count == 0 and (.lastError | length > 0)' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$todo_corrupt" | jq -e '
          .count == 0
          and .pendingCount == 0
          and .doneCount == 0
          and (.lastError | length > 0)
        ' >/dev/null || { echo "FAIL todo_corrupt=$todo_corrupt" >&2; exit 1; }

        if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_PPD_LOG" \
          | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
          echo "FAIL: QML errors detected in ppd/todo Quickshell log:" >&2
          cat "$QS_PPD_LOG" >&2
          exit 1
        fi

        # 6. Verify NIXOS_BAR_TRANSPARENT=1 seeds BarService.transparent when barTransparent is absent
        kill "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true

        BAR_STATE_HOME="$TMPDIR/bar-seed-state"
        BAR_RUNTIME_DIR="$TMPDIR/bar-seed-runtime"
        mkdir -p "$BAR_STATE_HOME/nixos-desktop" "$BAR_RUNTIME_DIR"
        jq -n --arg wp "$WALLPAPER_DIR/01-alpha.png" '{wallpaper: $wp, mode: "dark", scheme: "tonal-spot"}' > "$BAR_STATE_HOME/nixos-desktop/state.json"

        QS_BAR_LOG="$TMPDIR/quickshell-bar-seed.log"
        env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
          HOME="$HOME" \
          XDG_STATE_HOME="$BAR_STATE_HOME" \
          XDG_RUNTIME_DIR="$BAR_RUNTIME_DIR" \
          NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
          NIXOS_BAR_TRANSPARENT="1" \
          QT_QPA_PLATFORM=offscreen \
          "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_BAR_LOG" 2>&1 &
        qs_pid=$!

        loaded=0
        for _ in $(seq 1 80); do
          if grep -q "INFO: Configuration Loaded" "$QS_BAR_LOG" 2>/dev/null; then
            loaded=1
            break
          fi
          if ! kill -0 "$qs_pid" 2>/dev/null; then
            break
          fi
          sleep 0.1
        done
        test "$loaded" -eq 1

        seeded_bar_status="$(
          env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
            HOME="$HOME" \
            XDG_STATE_HOME="$BAR_STATE_HOME" \
            XDG_RUNTIME_DIR="$BAR_RUNTIME_DIR" \
            LC_ALL="C.UTF-8" \
            QT_QPA_PLATFORM=offscreen \
            "${quickshellPkg}/bin/qs" ipc -p "${shellRoot}/shell.qml" call bar status
        )"
        printf '%s\n' "$seeded_bar_status" | jq -e '
          .transparent == true
          and .declarativeDefault == true
          and .hasOverride == false
        ' >/dev/null || { echo "FAIL seeded_bar_status=$seeded_bar_status" >&2; exit 1; }

        # 7. Verify LauncherService clipboard text + image preview decoding, prune, delete, and wipe with mock cliphist
        kill "$qs_pid" 2>/dev/null || true
        wait "$qs_pid" 2>/dev/null || true

        CLIP_CACHE="$TMPDIR/clip-cache"
        CLIP_THUMB_DIR="$CLIP_CACHE/nixos-desktop/cliphist-thumbs"
        MOCK_CLIP_BIN="$TMPDIR/mock-clip-bin"
        CLIP_STATE="$TMPDIR/clip-state.tsv"
        CLIP_LOG="$TMPDIR/clip-actions.log"
        TINY_PNG="$TMPDIR/tiny-1x1.png"
        mkdir -p "$CLIP_THUMB_DIR" "$MOCK_CLIP_BIN"
        printf 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==' | base64 -d > "$TINY_PNG"
        test -s "$TINY_PNG"
        png_bytes="$(wc -c < "$TINY_PNG" | tr -d ' ')"

        printf '42\tHello clipboard world\n43\t[[ binary data %s B png 1x1 ]]\n' "$png_bytes" > "$CLIP_STATE"
        printf 'stale' > "$CLIP_THUMB_DIR/999.png"
        : > "$CLIP_LOG"

        cat > "$MOCK_CLIP_BIN/cliphist" <<'EOF'
    #!__BASH_BIN__
    set -euo pipefail
    state_file="__CLIP_STATE__"
    action_log="__CLIP_LOG__"
    tiny_png="__TINY_PNG__"
    case "''${1:-}" in
      list)
        cat "$state_file"
        ;;
      decode)
        IFS= read -r line || exit 1
        id="''${line%%	*}"
        if [ "$id" = "43" ]; then
          cat "$tiny_png"
        elif [ "$id" = "42" ]; then
          printf 'Hello clipboard world'
        else
          exit 1
        fi
        ;;
      delete)
        IFS= read -r line || exit 1
        id="''${line%%	*}"
        printf 'delete:%s\n' "$id" >> "$action_log"
        awk -F'\t' -v target="$id" '$1 != target' "$state_file" > "$state_file.tmp"
        mv -f "$state_file.tmp" "$state_file"
        ;;
      wipe)
        printf 'wipe\n' >> "$action_log"
        : > "$state_file"
        ;;
      *)
        exit 1
        ;;
    esac
    EOF
        sed -i \
          -e "s|__BASH_BIN__|${pkgs.bash}/bin/bash|g" \
          -e "s|__CLIP_STATE__|$CLIP_STATE|g" \
          -e "s|__CLIP_LOG__|$CLIP_LOG|g" \
          -e "s|__TINY_PNG__|$TINY_PNG|g" \
          "$MOCK_CLIP_BIN/cliphist"
        chmod +x "$MOCK_CLIP_BIN/cliphist"

        QS_CLIP_LOG="$TMPDIR/quickshell-clip.log"
        env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
          HOME="$HOME" \
          XDG_CACHE_HOME="$CLIP_CACHE" \
          XDG_STATE_HOME="$XDG_STATE_HOME" \
          XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
          PATH="$MOCK_CLIP_BIN:$PATH" \
          NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
          QT_QPA_PLATFORM=offscreen \
          "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_CLIP_LOG" 2>&1 &
        qs_pid=$!

        loaded=0
        for _ in $(seq 1 80); do
          if grep -q "INFO: Configuration Loaded" "$QS_CLIP_LOG" 2>/dev/null; then
            loaded=1
            break
          fi
          if ! kill -0 "$qs_pid" 2>/dev/null; then
            break
          fi
          sleep 0.1
        done
        test "$loaded" -eq 1

        qs_clip_ipc() {
          env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
            HOME="$HOME" \
            XDG_CACHE_HOME="$CLIP_CACHE" \
            XDG_STATE_HOME="$XDG_STATE_HOME" \
            XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
            PATH="$MOCK_CLIP_BIN:$PATH" \
            LC_ALL="C.UTF-8" \
            QT_QPA_PLATFORM=offscreen \
            "${quickshellPkg}/bin/qs" ipc -p "${shellRoot}/shell.qml" call "$@"
        }

        test "$(qs_clip_ipc clipboard refresh)" = "ok"
        clip_ready=""
        for _ in $(seq 1 60); do
          clip_ready="$(qs_clip_ipc clipboard status 2>/dev/null || true)"
          if printf '%s\n' "$clip_ready" | jq -e '
            .count == 2
            and .imageCount == 1
            and .loading == false
            and .error == ""
            and (.items | map(select(.id == "43")) | .[0].thumbPath | endswith("/nixos-desktop/cliphist-thumbs/43.png"))
          ' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$clip_ready" | jq -e '
          .count == 2
          and .imageCount == 1
          and .loading == false
          and .error == ""
          and (.items | map(select(.id == "42")) | .[0].isImage == false)
          and (.items | map(select(.id == "43")) | .[0].isImage == true)
          and (.items | map(select(.id == "43")) | .[0].thumbPath | endswith("/nixos-desktop/cliphist-thumbs/43.png"))
        ' >/dev/null || { echo "FAIL clip_ready=$clip_ready" >&2; exit 1; }
        test -s "$CLIP_THUMB_DIR/43.png"
        test ! -e "$CLIP_THUMB_DIR/999.png"

        # Delete image entry and verify cliphist delete + thumbnail removal
        test "$(qs_clip_ipc clipboard remove 9999)" = "missing"
        test "$(qs_clip_ipc clipboard remove 43)" = "ok"
        clip_after_del=""
        for _ in $(seq 1 60); do
          clip_after_del="$(qs_clip_ipc clipboard status 2>/dev/null || true)"
          if printf '%s\n' "$clip_after_del" | jq -e '.count == 1 and .imageCount == 0 and .loading == false' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$clip_after_del" | jq -e '.count == 1 and .imageCount == 0' >/dev/null || { echo "FAIL clip_after_del=$clip_after_del" >&2; exit 1; }
        grep -q '^delete:43$' "$CLIP_LOG"
        test ! -e "$CLIP_THUMB_DIR/43.png"

        # Wipe clipboard and verify cliphist wipe + thumbnail directory cleanup
        printf 'leftover' > "$CLIP_THUMB_DIR/777.png"
        test "$(qs_clip_ipc clipboard wipe)" = "ok"
        clip_after_wipe=""
        for _ in $(seq 1 60); do
          clip_after_wipe="$(qs_clip_ipc clipboard status 2>/dev/null || true)"
          if printf '%s\n' "$clip_after_wipe" | jq -e '.count == 0 and .imageCount == 0 and .loading == false' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$clip_after_wipe" | jq -e '.count == 0 and .imageCount == 0' >/dev/null || { echo "FAIL clip_after_wipe=$clip_after_wipe" >&2; exit 1; }
        grep -q '^wipe$' "$CLIP_LOG"
        test -z "$(find "$CLIP_THUMB_DIR" -mindepth 1 -maxdepth 1 -print)"

        if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_CLIP_LOG" \
          | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
          echo "FAIL: QML errors detected in clipboard Quickshell log:" >&2
          cat "$QS_CLIP_LOG" >&2
          exit 1
        fi

        touch "$out"
  ''
