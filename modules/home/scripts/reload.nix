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
    ];
    text = ''
      # Match Nix-wrapped quickshell binaries whose /proc/*/comm is truncated to ".quickshell-wra".
      qs_pattern='(^|/)(\.)?quickshell(-wrapped)?( |$)'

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
      if pgrep -f "$qs_pattern" >/dev/null 2>&1; then
        pkill -TERM -f "$qs_pattern" >/dev/null 2>&1 || true
        for _ in $(seq 1 30); do
          pgrep -f "$qs_pattern" >/dev/null 2>&1 || break
          sleep 0.1
        done
        if pgrep -f "$qs_pattern" >/dev/null 2>&1; then
          pkill -KILL -f "$qs_pattern" >/dev/null 2>&1 || true
          for _ in $(seq 1 10); do
            pgrep -f "$qs_pattern" >/dev/null 2>&1 || break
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

      if [ "$qs_ok" -eq 1 ]; then
        qs_up=0
        for _ in $(seq 1 20); do
          if pgrep -f "$qs_pattern" >/dev/null 2>&1; then
            qs_up=1
            break
          fi
          sleep 0.1
        done
        if [ "$qs_up" -eq 1 ]; then
          # Give the restarted shell a brief moment to claim the notification bus.
          sleep 0.5
        else
          qs_ok=0
          qs_err="Quickshell failed to stay running"
        fi
      fi

      if [ "$hypr_ok" -eq 1 ] && [ "$qs_ok" -eq 1 ]; then
        notify-send "Desktop Shell" "Reloaded Hyprland config and restarted Quickshell" || true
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
      notify-send -u critical "Desktop Shell Reload Failed" "$msg" || true
      exit 1
    '';
  };
in {
  home.packages = [nixosReloadShell];
}
