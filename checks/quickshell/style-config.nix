common: let
  inherit (common) pkgs pkgsWithOverlay quickshellPkg shellRoot envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
in
  mkCheck "quickshell-style-config" ''
    ${envPrelude}
    ${seedWallpaperAndTheme}
    ${cleanupHelper}

    # Verify stale settings.json attempting to shadow desktopShell/shellStyle/lucid keys
    # is rejected and absent from settings status, while NIXOS_SHELL_STYLE_JSON / DEFAULTS_JSON apply.
    mkdir -p "$XDG_STATE_HOME/nixos"
    cat > "$XDG_STATE_HOME/nixos/settings.json" <<'EOF'
    {
      "desktopShell": { "font": "Inter" },
      "shellStyle": "lucid",
      "isLucid": true,
      "font": "Inter",
      "reduceMotion": false,
      "ccLayout": "wide",
      "barWorkspaceStyle": "dots",
      "barShowControlCenter": true,
      "barShowClockActions": true,
      "barShowUpdates": true,
      "barClockActions": ["screenshot"],
      "rounding": 14
    }
    EOF

    QS_LOG="$TMPDIR/quickshell-style-config.log"
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
      HOME="$HOME" \
      XDG_STATE_HOME="$XDG_STATE_HOME" \
      XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
      NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
      NIXOS_SHELL_DEFAULTS_JSON='{"barShowWeather":true,"barShowClockActions":false,"barShowUpdates":false}' \
      NIXOS_SHELL_STYLE_JSON='{"font":"Google Sans Flex","reduceMotion":true,"barTopMargin":2,"barSideMargin":12,"barSpacing":6,"barContentScale":1.1,"barPopupGap":4,"barJoinedGroups":[["wifi","bluetooth"],["audio","battery"]],"barClockActions":["lidGuard","ocr","record","screenshot"],"barStyleClock":"stacked","barStyleTray":"collapsed","barStyleNotifications":"badge","ccLayout":"two-columns","ccCardBehindBlocks":false,"ccStyleSliders":"wavy","ccStyleBigTiles":"outline","ccStyleTiles":"shapes","ccStyleGauges":"dial","launcherModes":true,"launcherWidth":"wide","launcherDensity":"comfortable","launcherSearchPosition":"top","launcherModeBar":false,"notificationsShowIcons":false,"notificationsProgress":true,"notificationsInlineReply":false,"nightLightEnabled":true,"nightLightTemp":3800,"nightLightDayTemp":6500}' \
      QT_QPA_PLATFORM=offscreen \
      "${quickshellPkg}/bin/quickshell" --no-color -p "${shellRoot}/shell.qml" >"$QS_LOG" 2>&1 &
    qs_pid=$!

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
    test "$loaded" -eq 1

    shell_style=""
    for _ in $(seq 1 40); do
      shell_style="$(qs_ipc style status 2>/dev/null || true)"
      if printf '%s\n' "$shell_style" | jq -e '.font == "Google Sans Flex"' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done

    printf '%s\n' "$shell_style" | jq -e '
      .font == "Google Sans Flex"
      and .reduceMotion == true
      and .barTopMargin == 2
      and .barSideMargin == 12
      and .barSpacing == 6
      and ((.barContentScale - 1.1) | fabs < 0.001)
      and .barPopupGap == 4
      and (.barJoinedGroups == [["wifi","bluetooth"],["audio","battery"]])
      and (.barClockActions == ["lidGuard","ocr","record","screenshot"])
      and .barStyleClock == "stacked"
      and .barStyleTray == "collapsed"
      and .barStyleNotifications == "badge"
      and .ccLayout == "two-columns"
      and .ccCardBehindBlocks == false
      and .ccStyleSliders == "wavy"
      and .ccStyleBigTiles == "outline"
      and .ccStyleTiles == "shapes"
      and .ccStyleGauges == "dial"
      and .launcherModes == true
      and .launcherWidth == "wide"
      and .launcherDensity == "comfortable"
      and .launcherSearchPosition == "top"
      and .launcherModeBar == false
      and .notificationsShowIcons == false
      and .notificationsProgress == true
      and .notificationsInlineReply == false
      and .nightLightEnabled == true
      and .nightLightTemp == 3800
      and .nightLightDayTemp == 6500
      and (has("shellStyle") | not)
      and (has("isLucid") | not)
      and (has("lucidWidgets") | not)
    ' >/dev/null || { echo "FAIL shell_style=$shell_style" >&2; exit 1; }

    # Ensure stale settings.json is ignored completely and the settings IPC handler is absent.
    settings_out="$(qs_ipc settings status 2>&1 || true)"
    if ! printf '%s\n' "$settings_out" | grep -qiE 'target not found|unknown target|no target'; then
      echo "FAIL: settings IPC target must be removed (got: $settings_out)" >&2
      exit 1
    fi

    # Ensure zero QML runtime errors
    if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
      | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
      echo "FAIL: QML errors detected in style-config Quickshell log:" >&2
      cat "$QS_LOG" >&2
      exit 1
    fi

    touch $out
  ''
