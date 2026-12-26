common: let
  inherit (common) lib pkgs pkgsWithOverlay wallpaper quickshellPkg shellRoot envPrelude seedWallpaperAndTheme cleanupHelper mkCheck;
in
  mkCheck "quickshell-clipboard" ''
      ${envPrelude}
      ${seedWallpaperAndTheme}
      ${cleanupHelper}
          # 6. Verify LauncherService clipboard text + image preview decoding, prune, delete, and wipe with mock cliphist
          kill "$qs_pid" 2>/dev/null || true
          wait "$qs_pid" 2>/dev/null || true

          CLIP_CACHE="$TMPDIR/clip-cache"
          CLIP_THUMB_DIR="$CLIP_CACHE/nixos/cliphist-thumbs"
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
              and (.items | map(select(.id == "43")) | .[0].thumbPath | endswith("/nixos/cliphist-thumbs/43.png"))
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
            and (.items | map(select(.id == "43")) | .[0].thumbPath | endswith("/nixos/cliphist-thumbs/43.png"))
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

          touch $out
  ''
