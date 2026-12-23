common: let
  inherit (common) pkgs pkgsWithOverlay quickshellPkg shellRoot envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
in
  mkCheck "quickshell-style-config" ''
    ${envPrelude}
    ${seedWallpaperAndTheme}
    ${cleanupHelper}

    # Verify stale settings.json attempting to shadow desktopShell/shellStyle/lucid keys
    # is rejected and absent from settings status, while NIXOS_SHELL_* env vars apply.
    mkdir -p "$XDG_STATE_HOME/nixos"
    cat > "$XDG_STATE_HOME/nixos/settings.json" <<'EOF'
    {
      "desktopShell": { "font": "Inter" },
      "shellStyle": "lucid",
      "isLucid": true,
      "font": "Inter",
      "ccLayout": "wide",
      "barWorkspaceStyle": "dots",
      "barShowControlCenter": true,
      "rounding": 14
    }
    EOF

    QS_LOG="$TMPDIR/quickshell-style-config.log"
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
      HOME="$HOME" \
      XDG_STATE_HOME="$XDG_STATE_HOME" \
      XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
      NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
      NIXOS_BAR_SHOW_WEATHER="1" \
      NIXOS_SHELL_FONT="Google Sans Flex" \
      NIXOS_SHELL_BAR_TOP_MARGIN="2" \
      NIXOS_SHELL_BAR_SIDE_MARGIN="12" \
      NIXOS_SHELL_BAR_SPACING="6" \
      NIXOS_SHELL_BAR_CONTENT_SCALE="1.1" \
      NIXOS_SHELL_BAR_POPUP_GAP="4" \
      NIXOS_SHELL_BAR_JOINED_GROUPS='[["wifi","bluetooth"],["audio","battery"]]' \
      NIXOS_SHELL_BAR_STYLE_CLOCK="stacked" \
      NIXOS_SHELL_BAR_STYLE_TRAY="collapsed" \
      NIXOS_SHELL_BAR_STYLE_NOTIFICATIONS="badge" \
      NIXOS_SHELL_CC_LAYOUT="two-columns" \
      NIXOS_SHELL_CC_CARD_BEHIND_BLOCKS="0" \
      NIXOS_SHELL_CC_STYLE_SLIDERS="wavy" \
      NIXOS_SHELL_CC_STYLE_BIG_TILES="outline" \
      NIXOS_SHELL_CC_STYLE_TILES="shapes" \
      NIXOS_SHELL_CC_STYLE_GAUGES="dial" \
      NIXOS_SHELL_LAUNCHER_MODES="1" \
      NIXOS_SHELL_LAUNCHER_WIDTH="wide" \
      NIXOS_SHELL_LAUNCHER_DENSITY="comfortable" \
      NIXOS_SHELL_LAUNCHER_SEARCH_POSITION="top" \
      NIXOS_SHELL_LAUNCHER_MODE_BAR="0" \
      NIXOS_SHELL_NOTIFICATIONS_SHOW_ICONS="0" \
      NIXOS_SHELL_NOTIFICATIONS_PROGRESS="1" \
      NIXOS_SHELL_NOTIFICATIONS_INLINE_REPLY="0" \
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
      and .barTopMargin == 2
      and .barSideMargin == 12
      and .barSpacing == 6
      and ((.barContentScale - 1.1) | fabs < 0.001)
      and .barPopupGap == 4
      and (.barJoinedGroups == [["wifi","bluetooth"],["audio","battery"]])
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
      and (has("shellStyle") | not)
      and (has("isLucid") | not)
      and (has("lucidWidgets") | not)
    ' >/dev/null || { echo "FAIL shell_style=$shell_style" >&2; exit 1; }

    # settings.json rounding loaded normally, but declarative/removed keys are rejected and absent.
    settings_status="$(qs_ipc settings status)"
    printf '%s\n' "$settings_status" | jq -e '
      .rounding == 14
      and .barShowWeather == true
      and (has("desktopShell") | not)
      and (has("shellStyle") | not)
      and (has("isLucid") | not)
      and (has("font") | not)
      and (has("ccLayout") | not)
      and (has("barWorkspaceStyle") | not)
      and (has("barShowControlCenter") | not)
    ' >/dev/null || { echo "FAIL settings_status=$settings_status" >&2; exit 1; }

    test "$(qs_ipc settings set desktopShell foo)" = "invalid"
    test "$(qs_ipc settings set shellStyle lucid)" = "invalid"
    test "$(qs_ipc settings set font Inter)" = "invalid"
    test "$(qs_ipc settings set ccLayout wide)" = "invalid"

    # Ensure zero QML runtime errors
    if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
      | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
      echo "FAIL: QML errors detected in style-config Quickshell log:" >&2
      cat "$QS_LOG" >&2
      exit 1
    fi

    touch $out
  ''
