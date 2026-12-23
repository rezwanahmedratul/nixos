common: let
  inherit (common) pkgs pkgsWithOverlay quickshellPkg shellRoot envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
in
  mkCheck "quickshell-style-config" ''
    ${envPrelude}
    ${seedWallpaperAndTheme}
    ${cleanupHelper}

    # Case 1: NIXOS_SHELL_STYLE=clean with stale settings.json attempting to shadow style/lucid keys
    # and populated NIXOS_LUCID_* env vars must still report strict clean/disabled values.
    mkdir -p "$XDG_STATE_HOME/nixos"
    cat > "$XDG_STATE_HOME/nixos/settings.json" <<'EOF'
    {
      "shellStyle": "lucid",
      "isLucid": true,
      "lucidFont": "Google Sans Flex",
      "lucidBarShape": "notches",
      "lucidBarPosition": "bottom",
      "lucidControlCenterLayout": "wide",
      "lucidJellyMotion": true,
      "lucidGlassOpacity": 0.5,
      "rounding": 14
    }
    EOF

    QS_LOG="$TMPDIR/quickshell-style-clean.log"
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
      HOME="$HOME" \
      XDG_STATE_HOME="$XDG_STATE_HOME" \
      XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
      NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
      NIXOS_SHELL_STYLE="clean" \
      NIXOS_LUCID_FONT="Google Sans Flex" \
      NIXOS_LUCID_BAR_SHAPE="notches" \
      NIXOS_LUCID_BAR_POSITION="bottom" \
      NIXOS_LUCID_BAR_TOP_MARGIN="14" \
      NIXOS_LUCID_BAR_STYLE_CLOCK="stacked" \
      NIXOS_LUCID_BAR_JOINED_GROUPS='[["wifi","audio"]]' \
      NIXOS_LUCID_CC_LAYOUT="wide" \
      NIXOS_LUCID_LAUNCHER_WIDTH="wide" \
      NIXOS_LUCID_OSD_STYLE="notch" \
      NIXOS_LUCID_SESSION_LAYOUT="dock" \
      NIXOS_LUCID_WIDGETS='[{"type":"clock"}]' \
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

    clean_style=""
    for _ in $(seq 1 40); do
      clean_style="$(qs_ipc style status 2>/dev/null || true)"
      if printf '%s\n' "$clean_style" | jq -e '.shellStyle == "clean"' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done

    printf '%s\n' "$clean_style" | jq -e '
      .shellStyle == "clean"
      and .isLucid == false
      and .lucidFont == "Inter"
      and .lucidJellyMotion == false
      and .lucidExpressiveShapes == false
      and .lucidGlassEnable == false
      and .lucidGlassOpacity == 1
      and .lucidBarShape == "clean"
      and .lucidBarPosition == "top"
      and .lucidBarTopMargin == 0
      and .lucidBarSideMargin == 0
      and .lucidBarSpacing == 0
      and .lucidBarNotchFlare == 0
      and .lucidBarFullCorner == 0
      and .lucidBarHoverGrow == 0
      and .lucidBarContentScale == 1
      and .lucidBarJoinedGroups == []
      and .lucidBarJoinDividers == false
      and .lucidBarPopupNotched == false
      and .lucidBarPopupGap == 8
      and .lucidBarStyleClock == "inline"
      and .lucidBarStyleTray == "icons"
      and .lucidBarStyleNotifications == "dot"
      and .lucidBarStyleWorkspaces == "inherit"
      and .lucidControlCenterLayout == "classic"
      and .lucidCcCardBehindBlocks == false
      and .lucidCcStyleSliders == "plain"
      and .lucidCcStyleBigTiles == "pill"
      and .lucidCcStyleTiles == "round"
      and .lucidCcStyleGauges == "rings"
      and .lucidLauncherModes == false
      and .lucidLauncherWidth == "standard"
      and .lucidLauncherDensity == "compact"
      and .lucidLauncherSearchPosition == "top"
      and .lucidLauncherModeBar == false
      and .lucidGroupedNotifications == false
      and .lucidNotificationsShowIcons == false
      and .lucidNotificationsProgress == false
      and .lucidNotificationsInlineReply == false
      and .lucidOsdStyle == "pill"
      and .lucidSessionLayout == "grid"
      and .lucidOverviewAndSession == false
      and .lucidWidgets == []
      and (has("lucidPalette") | not)
    ' >/dev/null || { echo "FAIL clean_style=$clean_style" >&2; exit 1; }

    # settings.json rounding loaded normally, but style/lucid keys are rejected and absent from snapshot.
    settings_status="$(qs_ipc settings status)"
    printf '%s\n' "$settings_status" | jq -e '
      .rounding == 14
      and (has("shellStyle") | not)
      and (has("isLucid") | not)
      and (has("lucidBarShape") | not)
      and (has("lucidFont") | not)
      and (has("lucidControlCenterLayout") | not)
    ' >/dev/null || { echo "FAIL settings_status=$settings_status" >&2; exit 1; }

    test "$(qs_ipc settings set shellStyle lucid)" = "invalid"
    test "$(qs_ipc settings set lucidBarShape islands)" = "invalid"

    kill "$qs_pid" 2>/dev/null || true
    wait "$qs_pid" 2>/dev/null || true

    # Case 2: NIXOS_SHELL_STYLE=lucid propagates all declarative flags and parses JSON arrays.
    QS_LOG="$TMPDIR/quickshell-style-lucid.log"
    env -u WAYLAND_DISPLAY -u HYPRLAND_INSTANCE_SIGNATURE \
      HOME="$HOME" \
      XDG_STATE_HOME="$XDG_STATE_HOME" \
      XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
      NIXOS_THEME_BIN="${pkgsWithOverlay.nixos-theme}/bin/nixos-theme" \
      NIXOS_SHELL_STYLE="lucid" \
      NIXOS_LUCID_FONT="Google Sans Flex" \
      NIXOS_LUCID_JELLY_MOTION="1" \
      NIXOS_LUCID_EXPRESSIVE_SHAPES="0" \
      NIXOS_LUCID_GLASS_ENABLE="1" \
      NIXOS_LUCID_GLASS_OPACITY="0.72" \
      NIXOS_LUCID_BAR_SHAPE="notches" \
      NIXOS_LUCID_BAR_POSITION="bottom" \
      NIXOS_LUCID_BAR_TOP_MARGIN="12" \
      NIXOS_LUCID_BAR_SIDE_MARGIN="20" \
      NIXOS_LUCID_BAR_SPACING="6" \
      NIXOS_LUCID_BAR_NOTCH_FLARE="16" \
      NIXOS_LUCID_BAR_FULL_CORNER="10" \
      NIXOS_LUCID_BAR_HOVER_GROW="4" \
      NIXOS_LUCID_BAR_CONTENT_SCALE="1.1" \
      NIXOS_LUCID_BAR_JOINED_GROUPS='[["wifi","bluetooth"],["clock","indicators"]]' \
      NIXOS_LUCID_BAR_JOIN_DIVIDERS="0" \
      NIXOS_LUCID_BAR_POPUP_NOTCHED="1" \
      NIXOS_LUCID_BAR_POPUP_GAP="4" \
      NIXOS_LUCID_BAR_STYLE_CLOCK="stacked" \
      NIXOS_LUCID_BAR_STYLE_TRAY="collapsed" \
      NIXOS_LUCID_BAR_STYLE_NOTIFICATIONS="dot" \
      NIXOS_LUCID_BAR_STYLE_WORKSPACES="numbers" \
      NIXOS_LUCID_CC_LAYOUT="two-columns" \
      NIXOS_LUCID_CC_CARD_BEHIND_BLOCKS="0" \
      NIXOS_LUCID_CC_STYLE_SLIDERS="wavy" \
      NIXOS_LUCID_CC_STYLE_BIG_TILES="outline" \
      NIXOS_LUCID_CC_STYLE_TILES="shapes" \
      NIXOS_LUCID_CC_STYLE_GAUGES="dial" \
      NIXOS_LUCID_LAUNCHER_MODES="1" \
      NIXOS_LUCID_LAUNCHER_WIDTH="wide" \
      NIXOS_LUCID_LAUNCHER_DENSITY="comfortable" \
      NIXOS_LUCID_LAUNCHER_SEARCH_POSITION="top" \
      NIXOS_LUCID_LAUNCHER_MODE_BAR="0" \
      NIXOS_LUCID_NOTIFICATIONS_GROUPED="0" \
      NIXOS_LUCID_NOTIFICATIONS_SHOW_ICONS="0" \
      NIXOS_LUCID_NOTIFICATIONS_PROGRESS="0" \
      NIXOS_LUCID_NOTIFICATIONS_INLINE_REPLY="0" \
      NIXOS_LUCID_OSD_STYLE="pill" \
      NIXOS_LUCID_SESSION_LAYOUT="list" \
      NIXOS_LUCID_OVERVIEW_AND_SESSION="0" \
      NIXOS_LUCID_WIDGETS='[{"type":"clock","anchor":"top-left","offsetX":16}]' \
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

    lucid_style=""
    for _ in $(seq 1 40); do
      lucid_style="$(qs_ipc style status 2>/dev/null || true)"
      if printf '%s\n' "$lucid_style" | jq -e '.shellStyle == "lucid"' >/dev/null 2>&1; then
        break
      fi
      sleep 0.1
    done

    printf '%s\n' "$lucid_style" | jq -e '
      .shellStyle == "lucid"
      and .isLucid == true
      and .lucidFont == "Google Sans Flex"
      and .lucidJellyMotion == true
      and .lucidExpressiveShapes == false
      and .lucidGlassEnable == true
      and ((.lucidGlassOpacity - 0.72) | fabs < 0.001)
      and .lucidBarShape == "notches"
      and .lucidBarPosition == "bottom"
      and .lucidBarTopMargin == 12
      and .lucidBarSideMargin == 20
      and .lucidBarSpacing == 6
      and .lucidBarNotchFlare == 16
      and .lucidBarFullCorner == 10
      and .lucidBarHoverGrow == 4
      and ((.lucidBarContentScale - 1.1) | fabs < 0.001)
      and (.lucidBarJoinedGroups == [["wifi","bluetooth"],["clock","indicators"]])
      and .lucidBarJoinDividers == false
      and .lucidBarPopupNotched == true
      and .lucidBarPopupGap == 4
      and .lucidBarStyleClock == "stacked"
      and .lucidBarStyleTray == "collapsed"
      and .lucidBarStyleNotifications == "dot"
      and .lucidBarStyleWorkspaces == "numbers"
      and .lucidControlCenterLayout == "two-columns"
      and .lucidCcCardBehindBlocks == false
      and .lucidCcStyleSliders == "wavy"
      and .lucidCcStyleBigTiles == "outline"
      and .lucidCcStyleTiles == "shapes"
      and .lucidCcStyleGauges == "dial"
      and .lucidLauncherModes == true
      and .lucidLauncherWidth == "wide"
      and .lucidLauncherDensity == "comfortable"
      and .lucidLauncherSearchPosition == "top"
      and .lucidLauncherModeBar == false
      and .lucidGroupedNotifications == false
      and .lucidNotificationsShowIcons == false
      and .lucidNotificationsProgress == false
      and .lucidNotificationsInlineReply == false
      and .lucidOsdStyle == "pill"
      and .lucidSessionLayout == "list"
      and .lucidOverviewAndSession == false
      and (.lucidWidgets | length == 1 and .[0].type == "clock" and .[0].offsetX == 16)
    ' >/dev/null || { echo "FAIL lucid_style=$lucid_style" >&2; exit 1; }

    # Ensure zero QML runtime errors
    if grep -vE 'quickshell\.service\.pipewire\.loop|quickshell\.network: Network will not work' "$QS_LOG" \
      | grep -E '(^| )ERROR:|TypeError:|ReferenceError:|Cannot assign to non-existent|Failed to load configuration|Multiple component behavior'; then
      echo "FAIL: QML errors detected in style-config Quickshell log:" >&2
      cat "$QS_LOG" >&2
      exit 1
    fi

    touch $out
  ''
