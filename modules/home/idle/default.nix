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
            break
            ;;
        esac
      done < <(dbus-monitor --system \
        "type=signal,interface=org.freedesktop.login1.Manager,member=PrepareForSleep")
    '';
  };

  idleDim = pkgs.writeShellApplication {
    name = "nixos-idle-dim";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
    ];
    text = ''
      marker="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nixos-idle-dimmed"
      has_backlight=0
      for d in /sys/class/backlight/*; do
        if [ -e "$d" ]; then
          has_backlight=1
          break
        fi
      done
      [ "$has_backlight" -eq 1 ] || exit 0

      cur="$(brightnessctl -c backlight g 2>/dev/null || echo 0)"
      max="$(brightnessctl -c backlight m 2>/dev/null || echo 0)"
      if [ "$max" -gt 0 ] && [ "$((cur * 100))" -gt "$((max * 10))" ]; then
        brightnessctl -c backlight -s set 10% >/dev/null 2>&1 && touch "$marker"
      else
        rm -f "$marker"
      fi
    '';
  };

  idleRestore = pkgs.writeShellApplication {
    name = "nixos-idle-restore";
    runtimeInputs = [
      pkgs.brightnessctl
      pkgs.coreutils
    ];
    text = ''
      marker="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/nixos-idle-dimmed"
      [ -e "$marker" ] || exit 0
      rm -f "$marker"
      brightnessctl -c backlight -r >/dev/null 2>&1 || true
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
        after_sleep_cmd = "${idleRestore}/bin/nixos-idle-restore";
        ignore_dbus_inhibit = false;
      };

      listener = [
        {
          timeout = idleCfg.dimTimeout;
          on-timeout = "${idleDim}/bin/nixos-idle-dim";
          on-resume = "${idleRestore}/bin/nixos-idle-restore";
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
