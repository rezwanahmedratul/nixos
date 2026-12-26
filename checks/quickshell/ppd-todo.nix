common: let
  inherit (common) pkgs pkgsWithOverlay quickshellPkg shellRoot envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
in
  mkCheck "quickshell-ppd-todo" ''
      ${envPrelude}
      ${seedWallpaperAndTheme}
      ${cleanupHelper}
          # 5. Verify PowerProfileService enables powerprofilesctl ONLY when NIXOS_POWER_BACKEND == "ppd"
          kill "$qs_pid" 2>/dev/null || true
          wait "$qs_pid" 2>/dev/null || true

          PPD_STATE="$TMPDIR/ppd-active-profile"
          TODO_JSON="$XDG_STATE_HOME/nixos/todo.json"
          mkdir -p "$(dirname "$TODO_JSON")"
          printf '[{"id":"1","text":"Write docs","done":false}]\n' > "$TODO_JSON"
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

      touch $out
  ''
