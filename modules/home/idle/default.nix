{
  lib,
  pkgs,
  osConfig ? null,
  ...
}: let
  hasOsIdle = osConfig != null && osConfig ? nixos && osConfig.nixos ? idle;
  idleEnabled = osConfig.nixos.idle.enable or false;
  idleCfg =
    if hasOsIdle
    then osConfig.nixos.idle
    else {
      enable = false;
      dimTimeout = 150;
      lockTimeout = 300;
      dpmsTimeout = 330;
      suspendTimeout = 900;
    };

  lockWatcher = pkgs.writeShellApplication {
    name = "rice-lock-before-sleep-watch";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.dbus
      pkgs.jq
      pkgs.quickshell
    ];
    text = ''
      while read -r line; do
        case "$line" in
          *"boolean true"*)
            lock_res="$(qs ipc call lock lock 2>/dev/null || true)"
            if [ "$lock_res" = "missing-pam" ]; then
              break
            fi
            for _ in $(seq 1 130); do
              if [ "$(qs ipc call lock status 2>/dev/null | jq -r '.secure' 2>/dev/null)" = "true" ]; then
                break
              fi
              sleep 0.1
            done
            break
            ;;
        esac
      done < <(dbus-monitor --system \
        "type=signal,interface=org.freedesktop.login1.Manager,member=PrepareForSleep")
    '';
  };

  lockBeforeSleep = pkgs.writeShellApplication {
    name = "rice-lock-before-sleep";
    runtimeInputs = [
      pkgs.systemd
      lockWatcher
    ];
    text = ''
      exec systemd-inhibit --what=sleep --mode=delay \
        --who=nixos-rice --why="Lock screen before suspend" \
        rice-lock-before-sleep-watch
    '';
  };
in {
  services.hypridle = {
    enable = idleEnabled;
    settings = {
      general = {
        lock_cmd = "qs ipc call lock lock";
        before_sleep_cmd = "";
        after_sleep_cmd = "hyprctl dispatch dpms on && brightnessctl -r || true";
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
          on-timeout = "qs ipc call lock lock";
        }
        {
          timeout = idleCfg.dpmsTimeout;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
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
      ExecStart = "${lockBeforeSleep}/bin/rice-lock-before-sleep";
      Restart = "always";
      RestartSec = 2;
    };
    Install = {
      WantedBy = ["graphical-session.target"];
    };
  };
}
