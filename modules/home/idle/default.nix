{
  config,
  pkgs,
  ...
}: let
  idleCfg = config.desktop.host.idle;
  idleEnabled = idleCfg.enable;

  lockWatcher = pkgs.writeShellApplication {
    name = "nixos-lock-before-sleep-watch";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.dbus
      pkgs.hyprland
      pkgs.procps
      pkgs.systemd
    ];
    text = ''
      ready_file="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nixos-qylock-secure"
      while read -r line; do
        case "$line" in
          *"boolean true"*)
            if ! pgrep -f 'qylock/lock_shell\.qml' >/dev/null 2>&1; then
              rm -f "$ready_file"
              systemd-run --user --quiet --collect --unit=nixos-qylock-lock qylock-lock >/dev/null 2>&1 || true
            fi
            # Wait up to 10s (inside InhibitDelayMaxSec = 15) for WlSessionLock.secure.
            i=0
            while [ ! -e "$ready_file" ] && [ "$i" -lt 100 ]; do
              if [ "$i" -ge 5 ] \
                && ! pgrep -f 'qylock/lock_shell\.qml' >/dev/null 2>&1 \
                && ! systemctl --user is-active --quiet nixos-qylock-lock.service; then
                break
              fi
              sleep 0.1
              i=$((i + 1))
            done
            # Turn DPMS off so the screen cuts to black immediately and Hyprland
            # tracks dpmsStatus=false across s2idle suspend/resume.
            hyprctl eval "hl.dispatch(hl.dsp.dpms('off'))" >/dev/null 2>&1 || true
            break
            ;;
        esac
      done < <(dbus-monitor --system \
        "type=signal,interface=org.freedesktop.login1.Manager,member=PrepareForSleep")
    '';
  };

  lockBeforeSleep = pkgs.writeShellApplication {
    name = "nixos-lock-before-sleep";
    runtimeInputs = [
      pkgs.systemd
      lockWatcher
    ];
    text = ''
      exec systemd-inhibit --what=sleep --mode=delay \
        --who=nixos --why="Lock screen before suspend" \
        nixos-lock-before-sleep-watch
    '';
  };
in {
  services.hypridle = {
    enable = idleEnabled;
    settings = {
      general = {
        lock_cmd = "pgrep -f 'qylock/lock_shell\\.qml' >/dev/null 2>&1 || qylock-lock";
        before_sleep_cmd = "";
        after_sleep_cmd = "sleep 0.3 && hyprctl eval \"hl.dispatch(hl.dsp.dpms('on'))\" && (brightnessctl -r >/dev/null 2>&1 || true)";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = idleCfg.dimTimeout;
          on-timeout = "for d in /sys/class/backlight/*; do [ -e \"$d\" ] && exec ${pkgs.brightnessctl}/bin/brightnessctl -c backlight -s set 10%; done";
          on-resume = "for d in /sys/class/backlight/*; do [ -e \"$d\" ] && exec ${pkgs.brightnessctl}/bin/brightnessctl -c backlight -r; done";
        }
        {
          timeout = idleCfg.lockTimeout;
          on-timeout = "pgrep -f 'qylock/lock_shell\\.qml' >/dev/null 2>&1 || qylock-lock";
        }
        {
          timeout = idleCfg.dpmsTimeout;
          on-timeout = "hyprctl eval \"hl.dispatch(hl.dsp.dpms('off'))\"";
          on-resume = "hyprctl eval \"hl.dispatch(hl.dsp.dpms('on'))\"";
        }
        {
          timeout = idleCfg.suspendTimeout;
          on-timeout = "systemctl suspend";
        }
      ];
    };
  };

  # Always armed on graphical-session.target across all Hosts (never disarmed by Stay Awake).
  systemd.user.services.lock-before-sleep = {
    Unit = {
      Description = "Lock Desktop Shell screen before system sleep";
      After = ["graphical-session.target"];
      PartOf = ["graphical-session.target"];
    };
    Service = {
      Type = "simple";
      ExecStart = "${lockBeforeSleep}/bin/nixos-lock-before-sleep";
      Restart = "always";
      RestartSec = 2;
    };
    Install = {
      WantedBy = ["graphical-session.target"];
    };
  };
}
