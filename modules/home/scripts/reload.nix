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

  nixosReloadShell = pkgs.writeShellApplication {
    name = "nixos-reload-shell";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.libnotify
      pkgs.procps
      pkgs.quickshell
      pkgs.systemd
    ];
    text = ''
      # Match Nix-wrapped quickshell binaries whose /proc/*/comm is truncated to ".quickshell-wra".
      qs_pattern='(^|/)(\.)?quickshell(-wrapped)?( |$)'

      qs_running() {
        ps -eo stat=,args= | awk -v pat="$qs_pattern" '$1 !~ /^Z/ && $0 ~ pat { found=1 } END { exit !found }'
      }

      hypr_ok=1
      hypr_err=""
      if command -v hyprctl >/dev/null 2>&1; then
        lua_reload='_G.NIXOS_HYPR_RELOADING = true; local ok, err = pcall(function() local mods = { "nixos.vars", "nixos.colors", "nixos.settings", "nixos.animations", "nixos.rules" }; for _, m in ipairs(mods) do package.loaded[m] = nil end; for _, m in ipairs(mods) do require(m) end end); _G.NIXOS_HYPR_RELOADING = false; if not ok then error(err) end'
        if ! eval_out="$(hyprctl eval "$lua_reload" 2>&1)"; then
          hypr_ok=0
          hypr_err="Hyprland eval failed: ''${eval_out}"
        fi
      else
        hypr_ok=0
        hypr_err="hyprctl not found in PATH"
      fi

      # Stop existing Quickshell cleanly so bars/overlays never double-spawn.
      if qs_running; then
        pkill -TERM -f "$qs_pattern" >/dev/null 2>&1 || true
        for _ in $(seq 1 30); do
          qs_running || break
          sleep 0.1
        done
        if qs_running; then
          pkill -KILL -f "$qs_pattern" >/dev/null 2>&1 || true
          for _ in $(seq 1 10); do
            qs_running || break
            sleep 0.1
          done
        fi
      fi

      ${shellEnvExports}

      qs_ok=1
      qs_err=""
      if [ -f "''${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell.qml" ]; then
        nohup quickshell -n >/dev/null 2>&1 &
      elif [ -n "''${NIXOS_SHELL_PATH:-}" ] && [ -f "$NIXOS_SHELL_PATH/shell.qml" ]; then
        nohup quickshell -n -p "$NIXOS_SHELL_PATH/shell.qml" >/dev/null 2>&1 &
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
