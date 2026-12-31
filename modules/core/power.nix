{
  config,
  lib,
  pkgs,
  ...
}: let
  powerCfg = config.nixos.power;
  backend = powerCfg.backend;
  rememberProfilesActive = backend == "ppd" && powerCfg.rememberProfiles.enable;
  smartLidActive = powerCfg.smartLid.enable;

  sleepStatsScript = pkgs.writeShellApplication {
    name = "nixos-sleep-stats";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.gnused
    ];
    text = ''
            # Record battery energy delta, AC/USB-PD state, and S0ix hardware sleep
            # residency across suspend/hibernate so the Power Flyout Menu can show
            # real sleep drain. Runs as root from /etc/systemd/system-sleep/.
            set -u

            action="''${1:-}"
            sleep_type="''${2:-suspend}"

            power_supply_path="''${NIXOS_POWER_SUPPLY_PATH:-/sys/class/power_supply}"
            run_dir="''${NIXOS_SLEEP_RUN_DIR:-/run/nixos-sleep}"
            state_dir="''${NIXOS_SLEEP_STATE_DIR:-/var/lib/nixos-sleep}"
            suspend_stats_path="''${NIXOS_SUSPEND_STATS_PATH:-/sys/power/suspend_stats}"
            cpuidle_path="''${NIXOS_CPUIDLE_PATH:-/sys/devices/system/cpu/cpuidle}"
            mem_sleep_path="''${NIXOS_MEM_SLEEP_PATH:-/sys/power/mem_sleep}"
            uptime_path="''${NIXOS_UPTIME_PATH:-/proc/uptime}"
            pmc_debug_path="''${NIXOS_PMC_DEBUG_PATH:-/sys/kernel/debug/pmc_core}"
            amd_pmc_debug_path="''${NIXOS_AMD_PMC_DEBUG_PATH:-/sys/kernel/debug/amd_pmc}"

            pre_file="$run_dir/sleep-pre"
            last_run_file="$run_dir/last-sleep"
            last_state_file="$state_dir/last-sleep"
            history_file="$state_dir/sleep-history.tsv"

            read_int() {
              local value
              { value=$(<"$1"); } 2>/dev/null || return 1
              [[ $value =~ ^-?[0-9]+$ ]] || return 1
              printf '%s\n' "$value"
            }

            read_uptime_us() {
              local first
              { read -r first _ <"$uptime_path"; } 2>/dev/null || return 1
              awk -v t="$first" 'BEGIN { if (t + 0 <= 0) exit 1; printf "%.0f\n", t * 1000000 }'
            }

            # Treat Mains as external power unconditionally, and accept USB*/Wireless
            # system supplies (including USB-PD PPS reporting online=2) when no
            # present system battery is actively discharging.
            read_ac_online() {
              local supply s_type s_online s_status battery_discharging=false usb_or_wls_online=false

              for supply in "$power_supply_path"/*; do
                [[ -r $supply/type ]] || continue
                s_type=$(<"$supply/type")
                case "$s_type" in
                  Battery)
                    if [[ -r $supply/present && $(<"$supply/present") == "0" ]]; then
                      continue
                    fi
                    if [[ -r $supply/scope && $(<"$supply/scope") == "Device" ]]; then
                      continue
                    fi
                    if [[ -r $supply/status ]]; then
                      s_status=$(<"$supply/status")
                      if [[ $s_status == "Charging" ]]; then
                        printf '1\n'
                        return 0
                      elif [[ $s_status == "Discharging" ]]; then
                        battery_discharging=true
                      fi
                    fi
                    ;;
                  Mains)
                    [[ -r $supply/online && $(<"$supply/online") == "1" ]] || continue
                    printf '1\n'
                    return 0
                    ;;
                  USB | USB_*)
                    [[ -r $supply/online ]] || continue
                    s_online=$(<"$supply/online")
                    if [[ $s_online == "1" || $s_online == "2" ]] && [[ ! -r $supply/scope || $(<"$supply/scope") != "Device" ]]; then
                      usb_or_wls_online=true
                    fi
                    ;;
                  Wireless)
                    if [[ -r $supply/online && $(<"$supply/online") == "1" ]] && [[ ! -r $supply/scope || $(<"$supply/scope") != "Device" ]]; then
                      usb_or_wls_online=true
                    fi
                    ;;
                esac
              done

              if [[ $usb_or_wls_online == "true" && $battery_discharging == "false" ]]; then
                printf '1\n'
                return 0
              fi
              printf '0\n'
            }

            read_sleep_mode() {
              if [[ $sleep_type == "hibernate" || $sleep_type == "hybrid-sleep" ]]; then
                printf '%s\n' "$sleep_type"
                return 0
              fi
              if [[ -r $mem_sleep_path ]]; then
                local mode
                mode=$(sed -n 's/.*\[\([^]]*\)\].*/\1/p' "$mem_sleep_path")
                if [[ -n $mode ]]; then
                  printf '%s\n' "$mode"
                  return 0
                fi
              fi
              printf '%s\n' "$sleep_type"
            }

            # Aggregate present system batteries (excluding wireless peripherals with
            # scope=Device). Prefer energy_now/energy_full (uWh); on charge-based
            # batteries multiply uAh by voltage_min_design (uV) rather than
            # instantaneous voltage_now so open-circuit recovery does not skew drain.
            read_battery_energy() {
              local supply now_uwh=0 full_uwh=0 count=0
              local e_now e_full c_now c_full v_design

              for supply in "$power_supply_path"/*; do
                [[ -r $supply/type && $(<"$supply/type") == "Battery" ]] || continue
                if [[ -r $supply/present && $(<"$supply/present") == "0" ]]; then
                  continue
                fi
                if [[ -r $supply/scope && $(<"$supply/scope") == "Device" ]]; then
                  continue
                fi

                if e_now=$(read_int "$supply/energy_now") && e_full=$(read_int "$supply/energy_full") && (( e_full > 0 )); then
                  (( now_uwh += e_now ))
                  (( full_uwh += e_full ))
                  (( count++ ))
                elif c_now=$(read_int "$supply/charge_now") && c_full=$(read_int "$supply/charge_full") && (( c_full > 0 )); then
                  v_design=$(read_int "$supply/voltage_min_design" || read_int "$supply/voltage_now" || true)
                  if [[ -n ''${v_design:-} ]] && (( v_design > 0 )); then
                    (( now_uwh += (c_now * v_design) / 1000000 ))
                    (( full_uwh += (c_full * v_design) / 1000000 ))
                    (( count++ ))
                  fi
                fi
              done

              (( count > 0 && full_uwh > 0 )) || return 1
              printf '%s\t%s\n' "$now_uwh" "$full_uwh"
            }

            read_lpi_us() {
              read_int "$cpuidle_path/low_power_idle_system_residency_us" 2>/dev/null || printf '\n'
            }

            read_pmc_slp_s0_us() {
              if [[ -r $pmc_debug_path/slp_s0_residency_usec ]]; then
                read_int "$pmc_debug_path/slp_s0_residency_usec" 2>/dev/null || printf '\n'
              elif [[ -r $amd_pmc_debug_path/s0ix_stats ]]; then
                awk '/Residency Time:/ { print $3; exit }' "$amd_pmc_debug_path/s0ix_stats" 2>/dev/null || printf '\n'
              else
                printf '\n'
              fi
            }

            atomic_write() {
              local target=$1
              local dir tmp
              dir=$(dirname "$target")
              mkdir -p "$dir"
              tmp=$(mktemp "$dir/.tmp.XXXXXX") || return 1
              cat >"$tmp"
              chmod 0644 "$tmp"
              mv -fT "$tmp" "$target"
            }

            if [[ $action == "pre" ]]; then
              energy=$(read_battery_energy) || exit 0
              IFS=$'\t' read -r now_uwh full_uwh <<<"$energy"
              uptime_us=$(read_uptime_us) || exit 0
              ac_online=$(read_ac_online)
              mode=$(read_sleep_mode)
              lpi_us=$(read_lpi_us)
              pmc_us=$(read_pmc_slp_s0_us)

              atomic_write "$pre_file" <<EOF
      uptime_us	$uptime_us
      now_uwh	$now_uwh
      full_uwh	$full_uwh
      ac_online	$ac_online
      mode	$mode
      lpi_us	$lpi_us
      pmc_us	$pmc_us
      EOF
              exit 0
            fi

            if [[ $action == "post" ]]; then
              [[ -r $pre_file ]] || exit 0

              pre_uptime_us="" pre_now_uwh="" pre_full_uwh="" pre_ac="0" pre_mode="" pre_lpi_us="" pre_pmc_us=""
              while IFS=$'\t' read -r key val; do
                case "$key" in
                  uptime_us) pre_uptime_us=$val ;;
                  now_uwh) pre_now_uwh=$val ;;
                  full_uwh) pre_full_uwh=$val ;;
                  ac_online) pre_ac=$val ;;
                  mode) pre_mode=$val ;;
                  lpi_us) pre_lpi_us=$val ;;
                  pmc_us) pre_pmc_us=$val ;;
                esac
              done <"$pre_file"
              rm -f "$pre_file"

              [[ -n $pre_uptime_us && -n $pre_now_uwh && -n $pre_full_uwh ]] || exit 0
              energy=$(read_battery_energy) || exit 0
              IFS=$'\t' read -r post_now_uwh _ <<<"$energy"
              post_uptime_us=$(read_uptime_us) || exit 0
              post_ac=$(read_ac_online)
              post_lpi_us=$(read_lpi_us)
              post_pmc_us=$(read_pmc_slp_s0_us)
              last_hw_sleep_us=$(read_int "$suspend_stats_path/last_hw_sleep" 2>/dev/null || true)

              wall_us=$(( post_uptime_us - pre_uptime_us ))
              (( wall_us > 0 )) || exit 0
              duration_s=$(( (wall_us + 500000) / 1000000 ))
              (( duration_s > 0 )) || exit 0

              delta_uwh=$(( pre_now_uwh - post_now_uwh ))
              ac_plugged=0
              if [[ $pre_ac == "1" || $post_ac == "1" ]] || (( delta_uwh < 0 )); then
                ac_plugged=1
              fi

              # Compute S0ix residency only for s2idle suspends, rejecting 32-bit
              # Intel PMC counter wrap outliers (wraps every 2^32 us ~= 71.6 min).
              s0ix_pct=""
              if [[ $pre_mode == "s2idle" ]]; then
                u32_us=4294967296
                pmc_delta=""
                [[ -n $pre_pmc_us && -n $post_pmc_us ]] && pmc_delta=$(( post_pmc_us - pre_pmc_us ))
                lpi_delta=""
                [[ -n $pre_lpi_us && -n $post_lpi_us ]] && lpi_delta=$(( post_lpi_us - pre_lpi_us ))
                lpi_valid=0
                if [[ $lpi_delta =~ ^[0-9]+$ ]] &&
                  awk -v hw="$lpi_delta" -v wall="$wall_us" 'BEGIN { exit !(hw >= 0 && hw <= wall * 1.05) }'; then
                  lpi_valid=1
                fi

                hw_us=""
                for candidate in "''${last_hw_sleep_us:-}" "$pmc_delta"; do
                  [[ $candidate =~ ^[0-9]+$ ]] || continue
                  if (( candidate > 0 && candidate < u32_us && lpi_valid == 1 && lpi_delta > u32_us )) &&
                    awk -v wrapped="$(( candidate + u32_us ))" -v wall="$wall_us" 'BEGIN { exit !(wrapped <= wall * 1.05) }'; then
                    continue
                  fi
                  if awk -v hw="$candidate" -v wall="$wall_us" 'BEGIN { exit !(hw >= 0 && hw <= wall * 1.05) }'; then
                    hw_us=$candidate
                    break
                  fi
                done

                if [[ -z $hw_us && $lpi_valid == "1" ]]; then
                  hw_us=$lpi_delta
                fi

                if [[ -n $hw_us ]]; then
                  s0ix_pct=$(awk -v hw="$hw_us" -v wall="$wall_us" 'BEGIN {
                    pct = (hw / wall) * 100
                    if (pct < 0) pct = 0
                    if (pct > 100) pct = 100
                    printf "%.0f", pct
                  }')
                fi
              fi

              read -r delta_pct delta_wh drain_pct_hr drain_w < <(awk \
                -v delta_uwh="$delta_uwh" -v full_uwh="$pre_full_uwh" \
                -v dur_s="$duration_s" -v ac="$ac_plugged" 'BEGIN {
                  if (ac == 1 || delta_uwh < 0 || full_uwh <= 0) {
                    print "0 0 - -"
                    exit
                  }
                  dpct = (delta_uwh / full_uwh) * 100
                  dwh = delta_uwh / 1000000
                  if (dur_s >= 300) {
                    hrs = dur_s / 3600
                    printf "%.1f %.2f %.1f %.1f\n", dpct, dwh, dpct / hrs, dwh / hrs
                  } else {
                    printf "%.1f %.2f - -\n", dpct, dwh
                  }
                }')

              [[ $drain_pct_hr == "-" ]] && drain_pct_hr=""
              [[ $drain_w == "-" ]] && drain_w=""

              timestamp=$(date +%s)

              payload=$(cat <<EOF
      timestamp	$timestamp
      mode	$pre_mode
      duration_s	$duration_s
      ac_plugged	$ac_plugged
      delta_pct	$delta_pct
      delta_wh	$delta_wh
      drain_pct_hr	$drain_pct_hr
      drain_w	$drain_w
      s0ix_pct	$s0ix_pct
      EOF
              )
              printf '%s\n' "$payload" | atomic_write "$last_run_file"
              printf '%s\n' "$payload" | atomic_write "$last_state_file"

              mkdir -p "$state_dir"
              {
                [[ -r $history_file ]] && tail -n 49 "$history_file"
                printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' \
                  "$timestamp" "$pre_mode" "$duration_s" "$ac_plugged" \
                  "$delta_pct" "$delta_wh" "$drain_pct_hr" "$drain_w" "$s0ix_pct"
              } | atomic_write "$history_file"
            fi
    '';
  };

  lidPolicyScript = pkgs.writeShellApplication {
    name = "nixos-lid-policy";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
      pkgs.procps
      pkgs.systemd
    ];
    text = ''
      # Smart AC/external-display lid policy helper.
      # - AC + external display connected -> awake (do not lock, do not sleep)
      # - AC + internal display only      -> lock (without sleeping)
      # - Battery                         -> suspend (handled by logind; manual Lid Guard preserved)
      set -euo pipefail

      mode="''${1:---decide}"
      power_supply_path="''${NIXOS_POWER_SUPPLY_PATH:-/sys/class/power_supply}"
      drm_path="''${NIXOS_DRM_PATH:-/sys/class/drm}"
      lid_glob="''${NIXOS_LID_STATE_GLOB:-/proc/acpi/button/lid/*/state}"

      is_ac_online() {
        local supply s_type s_online s_status battery_discharging=false usb_or_wls_online=false

        for supply in "$power_supply_path"/*; do
          [[ -r $supply/type ]] || continue
          s_type=$(<"$supply/type")
          case "$s_type" in
            Battery)
              [[ -r $supply/present && $(<"$supply/present") == "0" ]] && continue
              [[ -r $supply/scope && $(<"$supply/scope") == "Device" ]] && continue
              if [[ -r $supply/status ]]; then
                s_status=$(<"$supply/status")
                if [[ $s_status == "Charging" ]]; then
                  return 0
                elif [[ $s_status == "Discharging" ]]; then
                  battery_discharging=true
                fi
              fi
              ;;
            Mains)
              [[ -r $supply/online && $(<"$supply/online") == "1" ]] && return 0
              ;;
            USB | USB_*)
              [[ -r $supply/online ]] || continue
              s_online=$(<"$supply/online")
              if [[ $s_online == "1" || $s_online == "2" ]] && [[ ! -r $supply/scope || $(<"$supply/scope") != "Device" ]]; then
                usb_or_wls_online=true
              fi
              ;;
            Wireless)
              if [[ -r $supply/online && $(<"$supply/online") == "1" ]] && [[ ! -r $supply/scope || $(<"$supply/scope") != "Device" ]]; then
                usb_or_wls_online=true
              fi
              ;;
          esac
        done

        [[ $usb_or_wls_online == "true" && $battery_discharging == "false" ]]
      }

      has_external_display() {
        local status connector name ext_names=() monitors
        for status in "$drm_path"/card*-*/status; do
          [[ -r $status ]] || continue
          connector="''${status%/status}"
          connector="''${connector##*/}"
          name="''${connector#card*-}"
          case "$name" in
            eDP-* | LVDS-* | DSI-*) continue ;;
          esac
          if [[ $(<"$status") == "connected" ]]; then
            ext_names+=("$name")
          fi
        done

        (( ''${#ext_names[@]} > 0 )) || return 1

        # If Hyprland is answering, verify at least one external output is enabled.
        if [[ ''${NIXOS_SKIP_HYPRCTL:-0} != "1" ]] && command -v hyprctl >/dev/null 2>&1; then
          if monitors=$(hyprctl monitors all -j 2>/dev/null) && [[ -n $monitors ]]; then
            local joined
            joined=$(printf '%s\n' "''${ext_names[@]}")
            if jq -e --arg outputs "$joined" \
              '($outputs | split("\n")) as $names | any(.[]; .disabled == false and (.name | IN($names[])))' \
              <<<"$monitors" >/dev/null 2>&1; then
              return 0
            else
              return 1
            fi
          fi
        fi

        return 0
      }

      lid_is_closed() {
        local f
        # shellcheck disable=SC2086
        for f in $lid_glob; do
          [[ -r $f ]] || continue
          if [[ $(<"$f") == *closed* ]]; then
            return 0
          fi
        done
        return 1
      }

      decide() {
        if ! is_ac_online; then
          printf 'suspend\n'
          return 0
        fi
        if has_external_display; then
          printf 'awake\n'
          return 0
        fi
        printf 'lock\n'
      }

      case "$mode" in
        --decide)
          decide
          ;;
        --handle-close)
          lid_is_closed || exit 0
          action=$(decide)
          if [[ $action == "lock" ]]; then
            # Manual Lid Guard only controls suspend; locking keeps the session secure on AC.
            if ! pgrep -f 'qylock/lock_shell\.qml' >/dev/null 2>&1; then
              systemd-run --user --quiet --collect --unit=nixos-qylock-lock qylock-lock >/dev/null 2>&1 || true
            fi
          fi
          ;;
        *)
          echo "Usage: nixos-lid-policy [--decide|--handle-close]" >&2
          exit 1
          ;;
      esac
    '';
  };

  smartLidWatch = pkgs.writeShellApplication {
    name = "nixos-smart-lid-watch";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.glib
      pkgs.util-linux
      lidPolicyScript
    ];
    text = ''
      set -uo pipefail
      while :; do
        while IFS= read -r line; do
          if [[ $line == *"'LidIsClosed': <true>"* ]]; then
            nixos-lid-policy --handle-close || true
          fi
        done < <(exec setpriv --pdeathsig TERM gdbus monitor --system \
          --dest org.freedesktop.UPower --object-path /org/freedesktop/UPower 2>/dev/null)
        sleep 2
      done
    '';
  };

  powerProfilesMemory = pkgs.writeShellApplication {
    name = "nixos-powerprofiles-memory";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.glib
      pkgs.gnugrep
      pkgs.gnused
      pkgs.power-profiles-daemon
      pkgs.systemd
      pkgs.util-linux
    ];
    text = ''
      # Persist the last selected power-profiles-daemon profile separately for
      # AC and battery and reapply automatically on plug/unplug.
      set -uo pipefail

      state_dir="''${NIXOS_POWERPROFILES_STATE_DIR:-/var/lib/nixos-powerprofiles}"
      mkdir -p "$state_dir"

      list_profiles() {
        powerprofilesctl list 2>/dev/null | sed -n 's/^[[:space:]]*\*\?[[:space:]]*\([a-z0-9-]\+\):[[:space:]]*$/\1/p'
      }

      profile_available() {
        local wanted="$1" p
        while IFS= read -r p; do
          [[ $p == "$wanted" ]] && return 0
        done < <(list_profiles)
        return 1
      }

      read_source() {
        local reading
        reading=$(busctl get-property org.freedesktop.UPower /org/freedesktop/UPower \
          org.freedesktop.UPower OnBattery 2>/dev/null) || return 1
        case "$reading" in
          "b true") printf 'battery\n' ;;
          "b false") printf 'ac\n' ;;
          *) return 1 ;;
        esac
      }

      read_active_profile() {
        powerprofilesctl get 2>/dev/null | tr -d '[:space:]'
      }

      atomic_write() {
        local target="$1" content="$2" tmp
        tmp=$(mktemp "$state_dir/.tmp.XXXXXX") || return 1
        printf '%s\n' "$content" >"$tmp"
        chmod 0644 "$tmp"
        mv -fT "$tmp" "$target"
      }

      save_profile() {
        local source="$1" profile="$2"
        [[ $source == "ac" || $source == "battery" ]] || return 1
        profile_available "$profile" || return 1
        atomic_write "$state_dir/$source" "$profile"
      }

      apply_for_source() {
        local source="$1" target=""
        if [[ -r "$state_dir/$source" ]]; then
          target=$(tr -d '[:space:]' <"$state_dir/$source")
        fi
        if [[ -z $target ]] || ! profile_available "$target"; then
          if [[ $source == "ac" ]] && profile_available performance; then
            target=performance
          else
            target=balanced
          fi
        fi
        if ! profile_available "$target"; then
          return 1
        fi
        powerprofilesctl set "$target" >/dev/null 2>&1 || return 1
        printf '%s\n' "$target"
      }

      cmd="''${1:---daemon}"
      if [[ $cmd == "--save" ]]; then
        src=$(read_source) || exit 1
        prof="''${2:-$(read_active_profile)}"
        save_profile "$src" "$prof"
        exit $?
      elif [[ $cmd == "--apply" ]]; then
        src="''${2:-}"
        [[ -n $src ]] || src=$(read_source) || exit 1
        apply_for_source "$src" >/dev/null
        exit $?
      fi

      last_source=""
      pending_profile=""

      sync_source() {
        local src applied
        src=$(read_source) || return 1
        if [[ $src != "$last_source" ]]; then
          applied=$(apply_for_source "$src") || return 1
          last_source="$src"
          pending_profile="$applied"
        fi
      }

      # Initial sync before watching D-Bus.
      sync_source || true

      while :; do
        while IFS= read -r line; do
          if [[ $line == *"'OnBattery'"* || $line == "The name org.freedesktop.UPower is owned by "* ]]; then
            delay=1
            attempts=0
            max_attempts=5
            until sync_source; do
              (( attempts++ ))
              if (( attempts >= max_attempts )); then
                break
              fi
              sleep "$delay"
              (( delay < 16 )) && delay=$((delay * 2))
            done
          elif [[ $line == *"'ActiveProfile'"* ]]; then
            current=$(read_active_profile)
            if [[ -n $current && $current == "$pending_profile" ]]; then
              pending_profile=""
            elif [[ -n $current ]]; then
              src=$(read_source) || continue
              if [[ $src == "$last_source" ]]; then
                save_profile "$src" "$current" || true
              fi
            fi
          fi
        done < <(
          (
            p1="" p2=""
            trap 'kill "$p1" "$p2" 2>/dev/null || true' EXIT TERM INT
            setpriv --pdeathsig TERM gdbus monitor --system \
              --dest org.freedesktop.UPower --object-path /org/freedesktop/UPower 2>/dev/null &
            p1=$!
            setpriv --pdeathsig TERM gdbus monitor --system \
              --dest net.hadess.PowerProfiles --object-path /net/hadess/PowerProfiles 2>/dev/null &
            p2=$!
            wait -n "$p1" "$p2"
          )
        )
        sleep 2
      done
    '';
  };
in {
  options.nixos.power = {
    backend = lib.mkOption {
      type = lib.types.enum [
        "ppd"
        "tlp"
        "auto-cpufreq"
        "none"
      ];
      default = "none";
      description = "Power management backend service for this Host (ppd, tlp, auto-cpufreq, or none).";
    };

    sleepStats.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Record battery energy delta, AC/USB-PD state, and S0ix hardware sleep residency across suspend/hibernate.";
    };

    smartLid.enable = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Enable smart AC/external-display lid policy (AC+external stays awake, AC+internal locks without sleeping, battery suspends). Preserves manual Lid Guard.";
    };

    rememberProfiles.enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Persist and automatically reapply the last selected power-profiles-daemon profile separately for AC and battery (active when backend is ppd).";
    };
  };

  config = {
    services = {
      upower.enable = true;

      power-profiles-daemon.enable = backend == "ppd";

      tlp = {
        enable = backend == "tlp";
        settings = lib.mkIf (backend == "tlp") {
          TLP_AUTO_SWITCH = 1;
          TLP_DEFAULT_MODE = "SAV";

          CPU_DRIVER_OPMODE_ON_AC = "active";
          CPU_DRIVER_OPMODE_ON_BAT = "active";
          CPU_DRIVER_OPMODE_ON_SAV = "active";

          CPU_SCALING_GOVERNOR_ON_AC = "performance";
          CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
          CPU_SCALING_GOVERNOR_ON_SAV = "powersave";

          CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
          CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
          CPU_ENERGY_PERF_POLICY_ON_SAV = "balance_power";

          CPU_MIN_PERF_ON_AC = 0;
          CPU_MAX_PERF_ON_AC = 100;
          CPU_MIN_PERF_ON_BAT = 0;
          CPU_MAX_PERF_ON_BAT = 50;
          CPU_MIN_PERF_ON_SAV = 0;
          CPU_MAX_PERF_ON_SAV = 50;

          CPU_BOOST_ON_AC = 1;
          CPU_BOOST_ON_BAT = 0;
          CPU_BOOST_ON_SAV = 0;

          CPU_HWP_DYN_BOOST_ON_AC = 1;
          CPU_HWP_DYN_BOOST_ON_BAT = 0;
          CPU_HWP_DYN_BOOST_ON_SAV = 0;

          PLATFORM_PROFILE_ON_AC = "performance";
          PLATFORM_PROFILE_ON_BAT = "low-power";
          PLATFORM_PROFILE_ON_SAV = "low-power";
        };
      };

      auto-cpufreq = {
        enable = backend == "auto-cpufreq";
        settings = lib.mkIf (backend == "auto-cpufreq") {
          charger = {
            governor = "performance";
            turbo = "auto";
          };
          battery = {
            governor = "powersave";
            turbo = "never";
          };
        };
      };

      logind.settings.Login.HandleLidSwitchExternalPower = lib.mkIf smartLidActive "ignore";
    };

    environment = {
      etc."systemd/system-sleep/nixos-sleep-stats" = lib.mkIf powerCfg.sleepStats.enable {
        source = "${sleepStatsScript}/bin/nixos-sleep-stats";
        mode = "0755";
      };

      systemPackages = lib.optionals smartLidActive [
        lidPolicyScript
      ];
    };

    systemd = {
      tmpfiles.rules = lib.optionals powerCfg.sleepStats.enable [
        "d /var/lib/nixos-sleep 0755 root root -"
      ];

      services.nixos-powerprofiles-memory = lib.mkIf rememberProfilesActive {
        description = "Remember and reapply power-profiles-daemon profile per AC/battery state";
        wantedBy = ["multi-user.target"];
        after = ["power-profiles-daemon.service" "upower.service"];
        wants = ["power-profiles-daemon.service" "upower.service"];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${powerProfilesMemory}/bin/nixos-powerprofiles-memory --daemon";
          StateDirectory = "nixos-powerprofiles";
          Restart = "always";
          RestartSec = 3;
        };
      };

      user.services.nixos-smart-lid = lib.mkIf smartLidActive {
        description = "Apply smart AC/external-display lid close policy";
        wantedBy = ["graphical-session.target"];
        after = ["graphical-session.target"];
        partOf = ["graphical-session.target"];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${smartLidWatch}/bin/nixos-smart-lid-watch";
          Restart = "always";
          RestartSec = 2;
        };
      };
    };
  };
}
