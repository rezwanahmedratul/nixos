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
      "lucidPalette": "nord",
      "lucidBarShape": "notches",
      "lucidBarPosition": "bottom",
      "lucidControlCenterLayout": "grid",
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
      NIXOS_LUCID_PALETTE="nord" \
      NIXOS_LUCID_BAR_SHAPE="notches" \
      NIXOS_LUCID_BAR_POSITION="bottom" \
      NIXOS_LUCID_BAR_JOINED_GROUPS='[["wifi","audio"]]' \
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
      and .lucidPalette == "matugen"
      and .lucidBarShape == "clean"
      and .lucidBarPosition == "top"
      and .lucidBarJoinedGroups == []
      and .lucidControlCenterLayout == "classic"
      and .lucidLauncherModes == false
      and .lucidGroupedNotifications == false
      and .lucidNotchOsd == false
      and .lucidOverviewAndSession == false
      and .lucidWidgets == []
    ' >/dev/null || { echo "FAIL clean_style=$clean_style" >&2; exit 1; }

    # settings.json rounding loaded normally, but style/lucid keys are rejected and absent from snapshot.
    settings_status="$(qs_ipc settings status)"
    printf '%s\n' "$settings_status" | jq -e '
      .rounding == 14
      and (has("shellStyle") | not)
      and (has("isLucid") | not)
      and (has("lucidPalette") | not)
      and (has("lucidBarShape") | not)
      and (has("lucidFont") | not)
    ' >/dev/null || { echo "FAIL settings_status=$settings_status" >&2; exit 1; }

    test "$(qs_ipc settings set shellStyle lucid)" = "invalid"
    test "$(qs_ipc settings set lucidPalette nord)" = "invalid"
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
      NIXOS_LUCID_PALETTE="tokyo-night" \
      NIXOS_LUCID_BAR_SHAPE="notches" \
      NIXOS_LUCID_BAR_POSITION="bottom" \
      NIXOS_LUCID_BAR_JOINED_GROUPS='[["wifi","bluetooth"],["clock","indicators"]]' \
      NIXOS_LUCID_CONTROL_CENTER_LAYOUT="grid" \
      NIXOS_LUCID_LAUNCHER_MODES="1" \
      NIXOS_LUCID_GROUPED_NOTIFICATIONS="0" \
      NIXOS_LUCID_NOTCH_OSD="1" \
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
      and .lucidPalette == "tokyo-night"
      and .lucidBarShape == "notches"
      and .lucidBarPosition == "bottom"
      and (.lucidBarJoinedGroups == [["wifi","bluetooth"],["clock","indicators"]])
      and .lucidControlCenterLayout == "grid"
      and .lucidLauncherModes == true
      and .lucidGroupedNotifications == false
      and .lucidNotchOsd == true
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
