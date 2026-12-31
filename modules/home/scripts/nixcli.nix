{
  lib,
  pkgs,
  ...
}: let
  stateLib = import ../../../lib/state.nix {inherit lib;};
  backupFiles = [".config/mimeapps.list.backup"];
  backupFilesInit = lib.concatMapStringsSep " " (f: "\"${f}\"") backupFiles;

  nixcli = pkgs.writeShellApplication {
    name = "nixcli";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      git
      gnugrep
      gnused
      inxi
      jq
      libnotify
      nettools
      nh
      nix
      nix-output-monitor
      nvd
      pciutils
      systemd
      util-linux
    ];
    text = ''
      VERSION="1.0.0"
      REPO_DIR="''${NIXOS_DIR:-''${NH_FLAKE:-$HOME/nixos}}"
      BACKUP_FILES=(${backupFilesInit})
      NH_ARGS=()

      print_help() {
        cat <<EOF
      nixos CLI Utility (nixcli) -- version $VERSION

      Usage: nixcli [command] [options]

      Commands:
        cleanup                 - Clean up old system generations. Can specify a number to keep.
        diag                    - Create a system diagnostic report (~/diag.txt).
        list-gens               - List user and system generations.
        rebuild                 - Rebuild and switch the NixOS configuration.
        rebuild-boot            - Rebuild and set as boot default (activates on next restart).
        reminder <subcmd>       - Manage systemd-run reminders (add, list/show [--json], clear).
        trim                    - Trim filesystems to improve SSD performance.
        update                  - Update the flake and rebuild the system.
        add-host [name] [prof]  - Copy hosts/default/ to hosts/<name>/ and configure profile.
        del-host [name]         - Remove an existing host configuration directory.
        help                    - Show this help message.

      Options for rebuild, rebuild-boot, and update:
        --dry, -n               - Show what would be done without doing it
        --ask, -a               - Ask for confirmation before proceeding
        --cores N               - Limit build to N cores (useful for VMs)
        --verbose, -v           - Show verbose output
        --no-nom                - Disable nix-output-monitor output
      EOF
      }

      verify_repo_and_host() {
        if [ ! -f "$REPO_DIR/flake.nix" ]; then
          echo "Error: flake.nix not found at $REPO_DIR" >&2
          echo "Set NIXOS_DIR or NH_FLAKE if your repository lives elsewhere." >&2
          exit 1
        fi

        local current_hostname
        current_hostname="$(hostname)"
        local host_dir="$REPO_DIR/hosts/$current_hostname"
        if [ ! -d "$host_dir" ] || [ ! -f "$host_dir/default.nix" ]; then
          echo "Error: Matching host not found at $host_dir" >&2
          echo "Hint: Run 'nixcli add-host $current_hostname' to create it from hosts/default/." >&2
          exit 1
        fi
      }

      handle_backups() {
        if [ ''${#BACKUP_FILES[@]} -eq 0 ]; then
          return
        fi

        local file_path full_path
        for file_path in "''${BACKUP_FILES[@]}"; do
          full_path="$HOME/$file_path"
          if [ -f "$full_path" ]; then
            echo "Removing stale backup file: $full_path"
            rm -f "$full_path"
          fi
        done
      }

      ${builtins.readFile ../../../scripts/lib/host-tools.sh}

      parse_nh_args() {
        NH_ARGS=()
        local options_selected=()
        shift

        while [ "$#" -gt 0 ]; do
          case "$1" in
            --dry | -n)
              NH_ARGS+=(--dry)
              options_selected+=("dry run mode")
              shift
              ;;
            --ask | -a)
              NH_ARGS+=(--ask)
              options_selected+=("confirmation prompts enabled")
              shift
              ;;
            --cores)
              if [ "$#" -ge 2 ] && [[ "$2" =~ ^[0-9]+$ ]]; then
                NH_ARGS+=(-- --cores "$2")
                options_selected+=("limited to $2 CPU cores")
                shift 2
              else
                echo "Error: --cores requires a numeric argument" >&2
                exit 1
              fi
              ;;
            --verbose | -v)
              NH_ARGS+=(--verbose)
              options_selected+=("verbose output enabled")
              shift
              ;;
            --no-nom)
              NH_ARGS+=(--no-nom)
              options_selected+=("nix-output-monitor disabled")
              shift
              ;;
            --)
              shift
              NH_ARGS+=(-- "$@")
              options_selected+=("additional arguments: $*")
              break
              ;;
            -*)
              echo "Warning: Unknown flag '$1' - passing through to nh" >&2
              NH_ARGS+=("$1")
              options_selected+=("flag '$1' passed through")
              shift
              ;;
            *)
              echo "Error: Unexpected argument '$1'" >&2
              exit 1
              ;;
          esac
        done

        if [ ''${#options_selected[@]} -gt 0 ]; then
          echo "Options selected:"
          local option
          for option in "''${options_selected[@]}"; do
            echo "  * $option"
          done
          echo
        fi
      }

      set_var() {
        set_var_in_file "$1" "$2" "$3"
      }

      reminder_usage() {
        cat <<EOF
      Usage: nixcli reminder add <duration> [message...]
             nixcli reminder list [-j|--json]
             nixcli reminder show [-j|--json]
             nixcli reminder clear

      Durations accept systemd-style spans (e.g. 30s, 5m, 1h30m, 2h, 1d)
      or a bare positive integer treated as minutes (e.g. 10 -> 10m).
      EOF
      }

      reminder_parse_duration_seconds() {
        local raw="$1" total=0 rest="" num="" unit="" mult=0
        if [[ "$raw" =~ ^[0-9]+$ ]]; then
          raw="''${raw}m"
        fi
        [[ "$raw" =~ ^([0-9]+[smhd])+$ ]] || return 1
        rest="$raw"
        while [[ -n "$rest" ]]; do
          if [[ "$rest" =~ ^([0-9]+)([smhd])(.*)$ ]]; then
            num="''${BASH_REMATCH[1]}"
            unit="''${BASH_REMATCH[2]}"
            rest="''${BASH_REMATCH[3]}"
            case "$unit" in
              s) mult=1 ;;
              m) mult=60 ;;
              h) mult=3600 ;;
              d) mult=86400 ;;
            esac
            total=$(( total + 10#$num * mult ))
          else
            return 1
          fi
        done
        (( total > 0 )) || return 1
        printf '%s\n' "$total"
      }

      reminder_format_remaining() {
        local seconds="$1" days=0 hours=0 mins=0 secs=0
        (( seconds < 0 )) && seconds=0
        days=$(( seconds / 86400 ))
        hours=$(( (seconds % 86400) / 3600 ))
        mins=$(( (seconds % 3600) / 60 ))
        secs=$(( seconds % 60 ))
        if (( days > 0 )); then
          printf '%dd %dh\n' "$days" "$hours"
        elif (( hours > 0 && mins > 0 )); then
          printf '%dh %dm\n' "$hours" "$mins"
        elif (( hours > 0 )); then
          printf '%dh\n' "$hours"
        elif (( mins > 0 && secs > 0 )); then
          printf '%dm %ds\n' "$mins" "$secs"
        elif (( mins > 0 )); then
          printf '%dm\n' "$mins"
        else
          printf '%ds\n' "$secs"
        fi
      }

      reminder_refresh_shell() {
        command -v qs >/dev/null 2>&1 || return 0
        qs ipc call reminders refresh >/dev/null 2>&1 || true
      }

      reminder_active_timers() {
        local now="$1"
        local systemctl_bin="''${NIXOS_SYSTEMCTL_BIN:-systemctl}"
        local raw=""
        raw="$("$systemctl_bin" --user list-timers --all --output=json "nixos-reminder-*.timer" 2>/dev/null || echo '[]')"
        printf '%s\n' "$raw" | jq -r --argjson now "$now" '
          if type == "array" then . else [] end
          | map(select(
              (.unit | type == "string")
              and (.next | type == "number")
              and ((.next / 1000000 | floor) > $now)
            ))
          | sort_by(.next)
          | .[]
          | [.unit, ((.next / 1000000) | floor)]
          | @tsv
        '
      }

      reminder_show_json() {
        local reminder_dir="$1" now="$2"
        local timer="" next=0 unit="" remaining=0 msg="" label="" at_time=""
        local count=0 tooltip="No pending reminders"
        local reminders_json="[]" item_json=""

        while IFS=$'\t' read -r timer next; do
          [[ -n "$timer" && "$next" =~ ^[0-9]+$ ]] || continue
          count=$(( count + 1 ))
          unit="''${timer%.timer}"
          remaining=$(( next - now ))
          msg=""
          if [[ -f "$reminder_dir/$unit.message" ]]; then
            msg="$(<"$reminder_dir/$unit.message")"
          fi
          label="''${msg:-Reminder}"
          at_time="$(date -d "@$next" +%H:%M)"
          item_json="$(jq -cn \
            --arg unit "$unit" \
            --arg timer "$timer" \
            --arg message "$msg" \
            --arg label "$label" \
            --arg remaining "$(reminder_format_remaining "$remaining")" \
            --arg atTime "$at_time" \
            --argjson remainingSeconds "$remaining" \
            --argjson at "$next" \
            '{unit:$unit,timer:$timer,message:$message,label:$label,remaining:$remaining,remainingSeconds:$remainingSeconds,at:$at,atTime:$atTime}')"
          reminders_json="$(jq -cn --argjson arr "$reminders_json" --argjson item "$item_json" '$arr + [$item]')"
        done < <(reminder_active_timers "$now")

        if (( count == 1 )); then
          tooltip="1 pending reminder"
        elif (( count > 1 )); then
          tooltip="$count pending reminders"
        fi

        jq -cn \
          --argjson count "$count" \
          --arg tooltip "$tooltip" \
          --argjson reminders "$reminders_json" \
          '{count:$count,active:($count > 0),tooltip:$tooltip,reminders:$reminders}'
      }

      reminder_show_text() {
        local reminder_dir="$1" now="$2"
        local timer="" next=0 unit="" remaining=0 msg="" label="" at_time="" found=0

        while IFS=$'\t' read -r timer next; do
          [[ -n "$timer" && "$next" =~ ^[0-9]+$ ]] || continue
          found=1
          unit="''${timer%.timer}"
          remaining=$(( next - now ))
          msg=""
          if [[ -f "$reminder_dir/$unit.message" ]]; then
            msg="$(<"$reminder_dir/$unit.message")"
          fi
          label="''${msg:-Reminder}"
          at_time="$(date -d "@$next" +%H:%M)"
          printf '%s — in %s (at %s)\n' "$label" "$(reminder_format_remaining "$remaining")" "$at_time"
        done < <(reminder_active_timers "$now")

        if (( !found )); then
          echo "No pending reminders."
        fi
      }

      handle_reminder() {
        local reminder_dir="''${NIXOS_REMINDERS_DIR:-''${XDG_RUNTIME_DIR:-/tmp}/nixos-reminders}"
        local now="''${NIXOS_REMINDERS_NOW:-$(date +%s)}"
        local subcmd="''${1:-show}"
        shift || true

        case "$subcmd" in
          add)
            local duration_raw="''${1:-}"
            shift || true
            local message="$*"
            if [[ -z "$duration_raw" ]]; then
              reminder_usage >&2
              exit 1
            fi
            local duration_sec=""
            if ! duration_sec="$(reminder_parse_duration_seconds "$duration_raw")"; then
              echo "Error: Invalid reminder duration '$duration_raw'" >&2
              reminder_usage >&2
              exit 1
            fi
            local display_dur=""
            display_dur="$(reminder_format_remaining "$duration_sec")"
            if [[ -z "$message" ]]; then
              message="Reminder ($display_dur elapsed)"
            fi
            local unit="" msg_file="" remind_at=""
            mkdir -p "$reminder_dir"
            chmod 700 "$reminder_dir"
            unit="nixos-reminder-''${now}-''${RANDOM}"
            msg_file="$reminder_dir/$unit.message"
            printf '%s' "$message" >"$msg_file"
            remind_at="$(date -d "@$(( now + duration_sec ))" +%H:%M)"

            # shellcheck disable=SC2016
            if ! systemd-run --user --quiet --collect \
              --on-active="''${duration_sec}s" \
              --timer-property=AccuracySec=1s \
              --unit="$unit" \
              bash -c 'notify-send -a "Reminder" -i alarm "Reminder" "$1" >/dev/null 2>&1 || true; rm -f "$2"; if command -v qs >/dev/null 2>&1; then qs ipc call reminders refresh >/dev/null 2>&1 || true; fi' \
              bash "$message" "$msg_file"; then
              rm -f "$msg_file"
              echo "Error: Failed to schedule reminder timer via systemd-run." >&2
              exit 1
            fi

            reminder_refresh_shell
            notify-send -u low -a "Reminder" -i alarm "Reminder set ($display_dur)" "$message (at $remind_at)" >/dev/null 2>&1 || true
            echo "Reminder set for $display_dur (at $remind_at): $message"
            ;;
          list | show)
            case "''${1:-}" in
              -j | --json)
                reminder_show_json "$reminder_dir" "$now"
                ;;
              "")
                reminder_show_text "$reminder_dir" "$now"
                ;;
              *)
                reminder_usage >&2
                exit 1
                ;;
            esac
            ;;
          clear)
            local systemctl_bin="''${NIXOS_SYSTEMCTL_BIN:-systemctl}"
            local units=""
            units="$("$systemctl_bin" --user list-timers --all --output=json "nixos-reminder-*.timer" 2>/dev/null \
              | jq -r 'if type == "array" then .[].unit else empty end' || true)"
            if [[ -n "$units" ]]; then
              local u=""
              while IFS= read -r u; do
                [[ -n "$u" ]] || continue
                "$systemctl_bin" --user stop "$u" "''${u%.timer}.service" >/dev/null 2>&1 || true
              done <<<"$units"
            fi
            rm -f "$reminder_dir"/nixos-reminder-*.message 2>/dev/null || true
            reminder_refresh_shell
            notify-send -u low -a "Reminder" -i alarm "Reminders cleared" "All pending reminders cancelled." >/dev/null 2>&1 || true
            echo "All pending reminders cleared."
            ;;
          help | -h | --help)
            reminder_usage
            ;;
          *)
            echo "Error: Unknown reminder subcommand '$subcmd'" >&2
            reminder_usage >&2
            exit 1
            ;;
        esac
      }

      if [ "$#" -eq 0 ]; then
        print_help
        exit 0
      fi

      case "$1" in
        cleanup)
          echo "Warning! This will remove old generations of your system."
          read -r -p "How many generations to keep (default: all)? " keep_count

          if [ -z "$keep_count" ]; then
            read -r -p "This will remove all but the current generation. Continue (y/N)? " -n 1 reply
            echo
            if [[ "$reply" =~ ^[Yy]$ ]]; then
              nh clean all -v
            else
              echo "Cleanup cancelled."
              exit 0
            fi
          else
            read -r -p "This will keep the last $keep_count generations. Continue (y/N)? " -n 1 reply
            echo
            if [[ "$reply" =~ ^[Yy]$ ]]; then
              nh clean all -k "$keep_count" -v
            else
              echo "Cleanup cancelled."
              exit 0
            fi
          fi

          log_dir="${stateLib.rootExpr}/${stateLib.subdirs.cleanupLogs}"
          mkdir -p "$log_dir"
          log_file="$log_dir/nixcli-cleanup-$(date +%Y-%m-%d_%H-%M-%S).log"
          echo "Cleanup completed at $(date -Iseconds)" >> "$log_file"
          find "$log_dir" -type f -mtime +3 -name "*.log" -delete >> "$log_file" 2>&1 || true
          echo "Cleanup logged to $log_file"
          ;;
        diag)
          echo "Generating system diagnostic report..."
          inxi --full > "$HOME/diag.txt"
          echo "Diagnostic report saved to $HOME/diag.txt"
          ;;
        help | -h | --help)
          print_help
          ;;
        list-gens)
          echo "--- User Generations ---"
          nix-env --list-generations || echo "Could not list user generations."
          echo ""
          echo "--- System Generations ---"
          nix profile history --profile /nix/var/nix/profiles/system || echo "Could not list system generations."
          ;;
        rebuild)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Starting NixOS rebuild for host: $current_hostname"
          if nh os switch "$REPO_DIR" --diff always --hostname "$current_hostname" "''${NH_ARGS[@]}"; then
            echo "Rebuild finished successfully"
          else
            echo "Rebuild failed" >&2
            exit 1
          fi
          ;;
        rebuild-boot)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Starting NixOS rebuild (boot) for host: $current_hostname"
          echo "Note: Configuration will be activated on next reboot"
          if nh os boot "$REPO_DIR" --diff always --hostname "$current_hostname" "''${NH_ARGS[@]}"; then
            echo "Rebuild-boot finished successfully"
            echo "New configuration set as boot default - restart to activate"
          else
            echo "Rebuild-boot failed" >&2
            exit 1
          fi
          ;;
        reminder)
          shift
          handle_reminder "$@"
          ;;
        trim)
          echo "Running 'sudo fstrim -v /' may take a few minutes and impact system performance."
          read -r -p "Run fstrim now? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            sudo fstrim -v /
            echo "fstrim complete."
          else
            echo "Trim operation cancelled."
          fi
          ;;
        update)
          verify_repo_and_host
          handle_backups
          parse_nh_args "$@"

          current_hostname="$(hostname)"
          echo "Updating flake and rebuilding system for host: $current_hostname"
          if nh os switch "$REPO_DIR" --diff always --hostname "$current_hostname" --update "''${NH_ARGS[@]}"; then
            echo "Update and rebuild finished successfully"
          else
            echo "Update and rebuild failed" >&2
            exit 1
          fi
          ;;
        add-host)
          new_host="''${2:-}"
          profile_arg="''${3:-}"

          if [ -z "$new_host" ]; then
            read -r -p "Enter the new hostname: " new_host
          fi
          if [ -z "$new_host" ] || [ "$new_host" = "default" ] || [[ ! "$new_host" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || [[ "$new_host" == *".."* ]]; then
            echo "Error: Invalid hostname '$new_host'." >&2
            exit 1
          fi

          hosts_root="$(realpath -m "$REPO_DIR/hosts")"
          host_dir="$(realpath -m "$hosts_root/$new_host")"
          if [[ "$host_dir" != "$hosts_root/"* ]]; then
            echo "Error: Invalid host path '$new_host'." >&2
            exit 1
          fi
          if [ -d "$host_dir" ]; then
            echo "Error: Host '$new_host' already exists at $host_dir." >&2
            exit 1
          fi

          echo "Copying hosts/default/ to $host_dir..."
          mkdir -p "$host_dir"
          cp -a "$REPO_DIR/hosts/default/." "$host_dir/"

          detected_profile=""
          if [ -n "$profile_arg" ] && valid_profile "$profile_arg"; then
            detected_profile="$profile_arg"
          else
            echo "Detecting GPU profile..."
            detected_profile="$(detect_gpu_profile)"
            if [ -n "$detected_profile" ]; then
              echo "Detected GPU profile: $detected_profile"
              read -r -p "Is this correct? (Y/n): " -n 1 reply
              echo
              if [[ "$reply" =~ ^[Nn]$ ]]; then
                detected_profile=""
              fi
            fi

            while [ -z "$detected_profile" ] || ! valid_profile "$detected_profile"; do
              read -r -p "Enter profile (intel, amd, nvidia, nvidia-laptop, amd-nvidia-hybrid, vm): " detected_profile
              if ! valid_profile "$detected_profile"; then
                echo "Invalid profile: $detected_profile"
                detected_profile=""
              fi
            done
          fi

          echo "Setting profile to '$detected_profile'..."
          sed -i -E "s|\.\./\.\./profiles/[A-Za-z0-9-]+|../../profiles/$detected_profile|" "$host_dir/default.nix"

          if [ -f "$host_dir/variables.nix" ]; then
            escaped_host="''${new_host//\\/\\\\}"
            escaped_host="''${escaped_host//\"/\\\"}"
            set_var "$host_dir/variables.nix" "host" "\"$escaped_host\""
          fi

          read -r -p "Generate new hardware.nix? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            echo "Generating hardware.nix..."
            # Redirect intentionally runs as the current user so hardware.nix stays user-owned.
            # shellcheck disable=SC2024
            sudo nixos-generate-config --show-hardware-config > "$host_dir/hardware.nix"
            echo "hardware.nix generated."
          fi

          echo "Staging hosts/$new_host in git..."
          git -C "$REPO_DIR" add "hosts/$new_host"
          echo "Host '$new_host' added with profile '$detected_profile'."
          ;;
        del-host)
          del_host="''${2:-}"
          if [ -z "$del_host" ]; then
            read -r -p "Enter the hostname to delete: " del_host
          fi
          if [ -z "$del_host" ] || [ "$del_host" = "default" ] || [[ ! "$del_host" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] || [[ "$del_host" == *".."* ]]; then
            echo "Error: Refusing to delete '$del_host'." >&2
            exit 1
          fi

          hosts_root="$(realpath -m "$REPO_DIR/hosts")"
          host_dir="$(realpath -m "$hosts_root/$del_host")"
          if [[ "$host_dir" != "$hosts_root/"* ]]; then
            echo "Error: Refusing to delete path outside hosts/: '$del_host'." >&2
            exit 1
          fi
          if [ ! -d "$host_dir" ]; then
            echo "Error: Host '$del_host' does not exist at $host_dir." >&2
            exit 1
          fi

          read -r -p "Are you sure you want to delete host '$del_host'? (y/N): " -n 1 reply
          echo
          if [[ "$reply" =~ ^[Yy]$ ]]; then
            echo "Deleting $host_dir..."
            rm -rf "$host_dir"
            git -C "$REPO_DIR" add -u "hosts/$del_host" 2>/dev/null || true
            echo "Host '$del_host' removed."
          else
            echo "Deletion cancelled."
          fi
          ;;
        *)
          echo "Error: Unknown command '$1'" >&2
          echo
          print_help
          exit 1
          ;;
      esac
    '';
  };
in {
  home.packages = [nixcli];
}
