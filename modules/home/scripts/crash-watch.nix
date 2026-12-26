{
  config,
  lib,
  pkgs,
  ...
}: let
  enabled = config.desktop.host.services.crashWatch.enable;

  crashWatch = pkgs.writeShellApplication {
    name = "nixos-crash-watch";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.libnotify
      pkgs.systemd
    ];
    text = ''
      # Watch systemd-coredump journal entries (coredumpctl source) for new
      # user crashes and send a desktop notification with app name, timestamp,
      # and an inspect hint.
      set -uo pipefail

      readonly COREDUMP_MESSAGE_ID="fc2e22bc6ee647b6b90729ab34a250b1"
      readonly target_uid="''${NIXOS_CRASH_UID:-$UID}"
      readonly dedupe_seconds="''${NIXOS_CRASH_DEDUPE_SECONDS:-60}"
      readonly ignore_pattern="''${NIXOS_CRASH_IGNORE:-}"

      # Parse one journal JSON entry into TSV: app<TAB>pid<TAB>signal<TAB>timestamp<TAB>exe
      # Returns non-zero if the entry should be ignored or is invalid.
      parse_crash_json() {
        local entry="$1"
        local uid="" comm="" pid="" exe="" signal="" cd_us=""
        local name="" ts=""

        IFS=$'\t' read -r uid comm pid exe signal cd_us < <(
          jq -r 'def field:
                   if type == "string" and . != "" then
                     gsub("[\t\r\n]"; "") | if . == "" then "-" else . end
                   elif type == "number" then
                     tostring
                   else "-"
                   end;
                 [(._UID | field),
                  (.COREDUMP_COMM | field),
                  (.COREDUMP_PID | field),
                  (.COREDUMP_EXE | field),
                  (.COREDUMP_SIGNAL_NAME | field),
                  (.COREDUMP_TIMESTAMP | field)] | join("\t")' <<<"$entry" 2>/dev/null
        ) || return 1

        [[ "$uid" =~ ^[0-9]+$ ]] || return 1
        (( uid == target_uid )) || return 1
        [[ "$pid" =~ ^[0-9]+$ ]] || return 1

        # Ignore CMake try_run/CheckCSourceCompiles probe failures.
        if [[ "$exe" =~ ^/(.*/)?CMakeFiles/(CMakeScratch/TryCompile-[^/]+|CMakeTmp)/([^/]+/)?cmTC_[[:xdigit:]]{5}$ ]]; then
          return 1
        fi

        # Prefer executable basename over comm (kernel truncates comm to 15 chars).
        name="$comm"
        if [[ "$exe" == /* ]]; then
          name="''${exe##*/}"
        fi
        name="''${name##*/}"
        [[ -n "$name" && "$name" != "-" && "$name" != "." && "$name" != ".." ]] || name="unknown"

        # Never notify about our own watcher.
        [[ "$name" == "nixos-crash-watch" ]] && return 1

        if [[ -n "$ignore_pattern" && "$name" =~ $ignore_pattern ]]; then
          return 1
        fi

        if [[ "$cd_us" =~ ^[0-9]{7,}$ ]]; then
          ts="$(date -d "@$(( cd_us / 1000000 ))" '+%Y-%m-%d %H:%M:%S' 2>/dev/null || date '+%Y-%m-%d %H:%M:%S')"
        else
          ts="$(date '+%Y-%m-%d %H:%M:%S')"
        fi

        [[ "$signal" == "-" ]] && signal=""
        printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$pid" "$signal" "$ts" "$exe"
      }

      wait_for_notifications() {
        local tries=0
        while (( tries < 40 )); do
          if busctl --user status org.freedesktop.Notifications >/dev/null 2>&1; then
            return 0
          fi
          sleep 0.25
          tries=$(( tries + 1 ))
        done
        return 1
      }

      announce_crash() {
        local name="$1" pid="$2" signal="$3" ts="$4"
        local title="$name crashed"
        if [[ -n "$signal" ]]; then
          title="$name crashed ($signal)"
        fi
        local body="Time: $ts"$'\n'"Inspect: coredumpctl info $pid"

        wait_for_notifications || return 1
        notify-send \
          -u critical \
          -a "Crash Watch" \
          -i dialog-error \
          "$title" \
          "$body" >/dev/null 2>&1
      }

      if [[ "''${1:-}" == "--parse-json" ]]; then
        line=""
        IFS= read -r line || exit 1
        parse_crash_json "$line"
        exit $?
      fi

      declare -A last_notified

      journalctl -f -n 0 -o json "MESSAGE_ID=$COREDUMP_MESSAGE_ID" 2>/dev/null |
        while IFS= read -r entry; do
          parsed=""
          parsed="$(parse_crash_json "$entry")" || continue
          IFS=$'\t' read -r name pid signal ts _ <<<"$parsed"
          now="$EPOCHSECONDS"
          if (( now - ''${last_notified[$name]:-0} < dedupe_seconds )); then
            continue
          fi
          if announce_crash "$name" "$pid" "$signal" "$ts"; then
            last_notified[$name]="$now"
          fi
        done
    '';
  };
in
  lib.mkIf enabled {
    home.packages = [crashWatch];

    systemd.user.services.nixos-crash-watch = {
      Unit = {
        Description = "Watch coredumpctl/journald for crashes and send desktop notifications";
        After = ["graphical-session.target"];
        PartOf = ["graphical-session.target"];
      };
      Service = {
        Type = "simple";
        ExecStart = "${crashWatch}/bin/nixos-crash-watch";
        Restart = "on-failure";
        RestartSec = 3;
      };
      Install = {
        WantedBy = ["graphical-session.target"];
      };
    };
  }
