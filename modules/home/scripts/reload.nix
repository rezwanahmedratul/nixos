{
  config,
  lib,
  pkgs,
  ...
}: let
  shellEnvExports = lib.concatStringsSep "\n" (
    lib.mapAttrsToList
    (k: v: "export ${k}=${lib.escapeShellArg (toString v)}")
    (config.desktop.shellEnv or {})
  );
  shellEnvNames = lib.concatStringsSep " " (lib.attrNames (config.desktop.shellEnv or {}));

  nixosReloadShell = pkgs.writeShellApplication {
    name = "nixos-reload-shell";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.dbus
      pkgs.libnotify
      pkgs.procps
      pkgs.quickshell
      pkgs.systemd
    ];
    text = ''
      # Match Nix-wrapped quickshell binaries whose /proc/*/comm is truncated to ".quickshell-wra",
      # while explicitly excluding qylock's lock_shell.qml instance.
      qs_pattern='(^|/)(\.)?quickshell(-wrapped)?( |$)'

      qs_pids() {
        ps -eo pid=,stat=,args= | awk -v pat="$qs_pattern" '
          $2 !~ /^Z/ {
            pid = $1
            $1 = ""
            $2 = ""
            line = $0
            if (line ~ pat && line !~ /qylock\/lock_shell\.qml/ && line !~ /lock_shell\.qml/) {
              print pid
            }
          }
        '
      }

      qs_running() {
        [ -n "$(qs_pids)" ]
      }

      hypr_ok=1
      hypr_err=""
      if command -v hyprctl >/dev/null 2>&1; then
        # Use `hyprctl reload` so Hyprland cleanly resets binds, submaps, rules, and hooks
        # instead of stacking duplicates via `hyprctl eval` (startup.lua is guarded by a
        # per-session marker file so autostart apps never double-launch).
        if ! reload_out="$(hyprctl reload 2>&1)"; then
          hypr_ok=0
          hypr_err="Hyprland reload failed: ''${reload_out}"
        fi
      else
        hypr_ok=0
        hypr_err="hyprctl not found in PATH"
      fi

      # Stop existing Quickshell cleanly so bars/overlays never double-spawn,
      # without ever killing an active qylock lockscreen process.
      mapfile -t old_pids < <(qs_pids)
      if [ "''${#old_pids[@]}" -gt 0 ]; then
        kill -TERM "''${old_pids[@]}" >/dev/null 2>&1 || true
        for _ in $(seq 1 30); do
          qs_running || break
          sleep 0.1
        done
        mapfile -t old_pids < <(qs_pids)
        if [ "''${#old_pids[@]}" -gt 0 ]; then
          kill -KILL "''${old_pids[@]}" >/dev/null 2>&1 || true
          for _ in $(seq 1 10); do
            qs_running || break
            sleep 0.1
          done
        fi
      fi

      # Reap any orphaned warp-cli listen child left behind by a prior shell instance.
      pkill -u "$(id -u)" -f 'warp-cli --no-ansi --listen status' >/dev/null 2>&1 || true

      ${shellEnvExports}

      if command -v dbus-update-activation-environment >/dev/null 2>&1; then
        dbus-update-activation-environment --systemd ${shellEnvNames} >/dev/null 2>&1 || true
      fi

      qs_log="''${XDG_RUNTIME_DIR:-/tmp}/nixos-shell.log"
      : >"$qs_log" 2>/dev/null || qs_log="/dev/null"
      qs_ok=1
      qs_err=""
      if [ -f "''${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell.qml" ]; then
        nohup quickshell -n >>"$qs_log" 2>&1 &
      elif [ -n "''${NIXOS_SHELL_PATH:-}" ] && [ -f "$NIXOS_SHELL_PATH/shell.qml" ]; then
        nohup quickshell -n -p "$NIXOS_SHELL_PATH/shell.qml" >>"$qs_log" 2>&1 &
      else
        qs_ok=0
        qs_err="Quickshell shell.qml not found"
      fi

      notif_ready=0
      if [ "$qs_ok" -eq 1 ]; then
        qs_up=0
        for _ in $(seq 1 20); do
          if qs_running; then
            qs_up=1
            break
          fi
          sleep 0.1
        done
        if [ "$qs_up" -eq 1 ]; then
          # Wait up to 5s for Quickshell to claim org.freedesktop.Notifications on D-Bus.
          for _ in $(seq 1 50); do
            if busctl --user status org.freedesktop.Notifications >/dev/null 2>&1; then
              notif_ready=1
              break
            fi
            sleep 0.1
          done
        else
          qs_ok=0
          qs_err="Quickshell failed to stay running"
        fi
      fi

      if [ "$hypr_ok" -eq 1 ] && [ "$qs_ok" -eq 1 ]; then
        if [ "$notif_ready" -eq 1 ]; then
          notify-send "Desktop Shell" "Reloaded Hyprland config and restarted Quickshell" 2>/dev/null || true
        fi
        exit 0
      fi

      msg=""
      [ "$hypr_ok" -eq 0 ] && msg="$hypr_err"
      if [ "$qs_ok" -eq 0 ]; then
        if [ -n "$msg" ]; then
          msg="$msg; $qs_err"
        else
          msg="$qs_err"
        fi
      fi
      printf '%s\n' "$msg" >&2
      if [ "$notif_ready" -eq 1 ]; then
        notify-send -u critical "Desktop Shell Reload Failed" "$msg" 2>/dev/null || true
      fi
      exit 1
    '';
  };
in {
  home.packages = [nixosReloadShell];
}
