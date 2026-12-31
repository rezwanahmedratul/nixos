common: let
  inherit (common) lib pkgs pkgsWithOverlay wallpaper quickshellPkg shellRoot envPrelude mkCheck;
in
  mkCheck "quickshell-ipc" ''
    ${envPrelude}
        # 4. Seed Runtime Layer state via nixos-theme and test offscreen ShellRoot load + IPC
        WALLPAPER_DIR="$TMPDIR/wallpapers"
        mkdir -p "$WALLPAPER_DIR"
        cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/01-alpha.png"
        cp ${lib.escapeShellArg "${wallpaper}"} "$WALLPAPER_DIR/02-beta.png"

        ${pkgsWithOverlay.nixos-theme}/bin/nixos-theme "$WALLPAPER_DIR/01-alpha.png" dark tonal-spot
        COLORS_JSON="$XDG_STATE_HOME/nixos/generated/colors.json"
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
        STATE_JSON="$XDG_STATE_HOME/nixos/state.json"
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
        test "$(qs_ipc session toggleAction reboot)" = "true"
        test "$(qs_ipc session toggleAction poweroff)" = "true"
        test "$(qs_ipc session toggleAction poweroff)" = "false"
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

        # Verify the custom Desktop Shell lock IPC target is removed (qylock-lock handles locking).
        lock_target_count="$(grep -rnE 'target:[[:space:]]*"lock"' "${shellRoot}" | wc -l || true)"
        test "$lock_target_count" -eq 0
        grep -q 'qylock-lock' "${shellRoot}/services/LauncherService.qml"

        # Exercise NotificationService (history, toast creation, DND persistence & suppression, keyboard mode, dismiss/clear)
        NOTIF_JSON="$XDG_STATE_HOME/nixos/notifications.json"
        qs_ipc notifications status | jq -e '
          .historyCount == 0
          and .toastCount == 0
          and .heldCount == 0
          and .liveCount == 0
          and .dnd == false
          and .keyboardMode == false
          and .fullscreen == false
          and has("pinnedScreen")
        ' >/dev/null
        test "$(qs_ipc notifications toggleKeyboard)" = "false"
        nid1="$(qs_ipc notifications push "Test Title" "Your verification code is 482913" "test-app")"
        test "$nid1" -ge 1
        qs_ipc notifications status | jq -e '.historyCount == 1 and .toastCount == 1 and .liveCount == 1' >/dev/null
        test "$(qs_ipc notifications toggleKeyboard)" = "true"
        qs_ipc notifications status | jq -e '.keyboardMode == true' >/dev/null
        test "$(qs_ipc notifications stopKeyboard)" = "false"
        qs_ipc notifications status | jq -e '.keyboardMode == false' >/dev/null
        test "$(qs_ipc notifications toggleDnd)" = "true"
        notif_dnd_saved=0
        for _ in $(seq 1 40); do
          if [ -s "$NOTIF_JSON" ] && jq -e '.dnd == true' "$NOTIF_JSON" >/dev/null 2>&1; then
            notif_dnd_saved=1
            break
          fi
          sleep 0.1
        done
        test "$notif_dnd_saved" -eq 1 || { echo "FAIL notifications.json did not persist dnd=true" >&2; exit 1; }
        nid2="$(qs_ipc notifications push "DND Title" "Suppressed toast" "chat-app")"
        test "$nid2" -gt "$nid1"
        qs_ipc notifications status | jq -e '.dnd == true and .historyCount == 2 and .toastCount == 1' >/dev/null
        test "$(qs_ipc notifications dismissAll)" = "ok"
        qs_ipc notifications status | jq -e '.historyCount == 2 and .toastCount == 0 and .liveCount == 0' >/dev/null
        test "$(qs_ipc notifications clear)" = "ok"
        qs_ipc notifications status | jq -e '.historyCount == 0 and .toastCount == 0' >/dev/null
        test "$(qs_ipc notifications toggleDnd)" = "false"
        notif_dnd_cleared=0
        for _ in $(seq 1 40); do
          if [ -s "$NOTIF_JSON" ] && jq -e '.dnd == false' "$NOTIF_JSON" >/dev/null 2>&1; then
            notif_dnd_cleared=1
            break
          fi
          sleep 0.1
        done
        test "$notif_dnd_cleared" -eq 1 || { echo "FAIL notifications.json did not persist dnd=false" >&2; exit 1; }

        # Exercise OsdService IPC (volume, brightness, CapsLock, close)
        test "$(qs_ipc osd showVolume)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "volume"' >/dev/null
        test "$(qs_ipc osd showBrightness)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "brightness"' >/dev/null
        test "$(qs_ipc osd showBrightnessPercent 42)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "brightness" and .value == 42 and .label == "42%"' >/dev/null
        test "$(qs_ipc osd setCapsLock on)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "capslock" and .capsLockOn == true' >/dev/null
        test "$(qs_ipc osd setCapsLock off)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "capslock" and .capsLockOn == false' >/dev/null
        test "$(qs_ipc osd showCapsLock)" = "ok"
        test "$(qs_ipc osd showDisplay extended)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "display" and .label == "Extended" and .hasProgress == false' >/dev/null
        test "$(qs_ipc osd showDisplay mirrored)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "display" and .label == "Mirrored" and .hasProgress == false' >/dev/null
        test "$(qs_ipc osd showDisplay single)" = "ok"
        qs_ipc osd status | jq -e '.active == true and .kind == "display" and .label == "No external display" and .hasProgress == false' >/dev/null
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
          and (.thumbDir | endswith("/nixos/cliphist-thumbs"))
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
        test "$(qs_ipc pomodoro setCustomDuration 0)" = "false"
        test "$(qs_ipc pomodoro setCustomDuration 86400)" = "false"
        test "$(qs_ipc pomodoro setCustomDuration 90)" = "true"
        qs_ipc pomodoro status | jq -e '
          .mode == "custom"
          and .running == false
          and .durationSeconds == 90
          and .customDurationSeconds == 90
          and .remainingSeconds == 90
          and .formattedTime == "01:30"
        ' >/dev/null
        test "$(qs_ipc pomodoro setCustomDuration 3661)" = "true"
        qs_ipc pomodoro status | jq -e '
          .mode == "custom"
          and .durationSeconds == 3661
          and .formattedTime == "01:01:01"
        ' >/dev/null
        test "$(qs_ipc pomodoro setMode focus)" = "true"
        test "$(qs_ipc pomodoro setMode custom)" = "true"
        qs_ipc pomodoro status | jq -e '
          .mode == "custom"
          and .durationSeconds == 3661
          and .formattedTime == "01:01:01"
        ' >/dev/null
        test "$(qs_ipc pomodoro setMode focus)" = "true"

        # Exercise RemindersService IPC (graceful when nixcli absent in sandbox)
        qs_ipc reminders status | jq -e '
          has("active") and .active == false
          and has("count") and .count == 0
          and has("reminders") and (.reminders | type == "array")
          and has("badgeLabel")
        ' >/dev/null

        # Exercise TodoService IPC (missing file -> add -> toggle -> remove -> clearDone -> persistence)
        TODO_JSON="$XDG_STATE_HOME/nixos/todo.json"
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

        # Verify declarative Theme Engine properties and wallhaven popup IPC
        qs_ipc theme status | jq -e '.scheme == "tonal-spot" and .transitionKind == "slanted"' >/dev/null
        test "$(qs_ipc wallhaven open)" = "true"
        test "$(qs_ipc wallhaven close)" = "false"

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

        # Exercise Weather and OSK IPC handlers (Settings Window and settings IPC are removed)
        test "$(qs_ipc weather toggle)" = "true"
        test "$(qs_ipc weather close)" = "false"
        qs_ipc weatherData status | jq -e 'has("hasData") and has("icon") and has("temp") and has("forecastCount") and has("retryCount") and has("online")' >/dev/null
        qs_ipc battery status | jq -e 'has("hasBattery") and has("chargeRateFresh") and has("s0ixPct") and has("usageHasData")' >/dev/null
        qs_ipc nightLight status | jq -e '.available == false and .enabled == false and .nightTemp == 4000 and .dayTemp == 6500' >/dev/null
        test "$(qs_ipc nightLight toggle)" = "disabled"
        test "$(qs_ipc osk toggle)" = "true"
        test "$(qs_ipc osk close)" = "false"

        # Exercise UpdatesService IPC (flake-only status + missing flake.lock error path)
        qs_ipc updates status | jq -e '
          .checking == false
          and .hasChecked == false
          and .hasUpdates == false
          and .outdatedCount == 0
          and (.outdated | length == 0)
          and (.outdatedNames | length == 0)
          and (.lastCheckedMs == 0)
          and has("lastError")
          and has("repoDir")
          and has("defaultTerminal")
        ' >/dev/null
        test "$(qs_ipc updates check)" = "ok"
        updates_after=""
        for _ in $(seq 1 40); do
          updates_after="$(qs_ipc updates status 2>/dev/null || true)"
          if printf '%s\n' "$updates_after" | jq -e '.checking == false and .checkCount >= 1' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$updates_after" | jq -e '
          .checking == false
          and .checkCount == 1
          and .hasUpdates == false
          and .lastError == "flake.lock not found"
        ' >/dev/null || { echo "FAIL updates_after=$updates_after" >&2; exit 1; }
        test "$(qs_ipc updates open)" = "true"
        test "$(qs_ipc updates close)" = "false"
        test "$(qs_ipc updates toggle)" = "true"
        test "$(qs_ipc updates toggle)" = "false"

        # Verify hotspot stays unprobed at startup so socket-activated daemon stays dormant
        qs_ipc hotspot status | jq -e '.probed == false and .available == false and .active == false' >/dev/null

        # Exercise all Flyout Menu IPC targets (including hotspotMenu)
        for menu in wifiMenu bluetoothMenu brightnessMenu audioMenu powerMenu clockMenu updatesMenu todoMenu hotspotMenu; do
          test "$(qs_ipc "$menu" toggle)" = "true"
          test "$(qs_ipc "$menu" toggle)" = "false"
          test "$(qs_ipc "$menu" open)" = "true"
          test "$(qs_ipc "$menu" close)" = "false"
        done

        # Verify hotspot popup mutual exclusion with controlCenter & clean degradation when nixos-hotspot is absent
        test "$(qs_ipc controlCenter open)" = "true"
        test "$(qs_ipc hotspotMenu open)" = "true"
        test "$(qs_ipc controlCenter toggle)" = "true"
        test "$(qs_ipc hotspotMenu toggle)" = "true"
        test "$(qs_ipc hotspotMenu close)" = "false"
        test "$(qs_ipc controlCenter close)" = "false"
        # Trigger lazy capability probe explicitly (headless sandbox has zero Wayland outputs so HotspotMenu is not loaded)
        test "$(qs_ipc hotspot refreshCapabilities)" = "true"
        hotspot_state=""
        for _ in $(seq 1 40); do
          hotspot_state="$(qs_ipc hotspot status 2>/dev/null || true)"
          if printf '%s\n' "$hotspot_state" | jq -e '.probed == true' >/dev/null 2>&1; then
            break
          fi
          sleep 0.1
        done
        printf '%s\n' "$hotspot_state" | jq -e '
          .probed == true
          and .available == false
          and .supported == false
          and .active == false
          and .state == "off"
        ' >/dev/null || { echo "FAIL hotspot_state=$hotspot_state" >&2; exit 1; }

        # Ensure zero QML runtime errors or criticals in log (ignore expected sandbox missing daemons)
        if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
          | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
          echo "FAIL: QML errors detected in offscreen Quickshell log:" >&2
          cat "$QS_LOG" >&2
          exit 1
        fi

    touch $out
  ''
