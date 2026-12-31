{pkgs, ...}: let
  nixosRecord = pkgs.writeShellApplication {
    name = "nixos-record";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.ffmpeg
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.gpu-screen-recorder
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
      pkgs.pulseaudio
      pkgs.slurp
      pkgs.util-linux
      pkgs.v4l-utils
      pkgs.wf-recorder
    ];
    text = ''
      runtime_dir="''${XDG_RUNTIME_DIR:-''${XDG_STATE_HOME:-$HOME/.local/state}/nixos}"
      mkdir -p "$runtime_dir" || exit 1
      if [[ -z ''${XDG_RUNTIME_DIR:-} ]]; then
        chmod 700 "$runtime_dir" || exit 1
      fi

      state_file="$runtime_dir/nixos-record.file"
      rec_pid_file="$runtime_dir/nixos-record.pid"
      webcam_pid_file="$runtime_dir/nixos-record-webcam.pid"
      pa_modules_file="$runtime_dir/nixos-record.pa-modules"
      starting_file="$runtime_dir/nixos-record.starting"
      cancel_file="$runtime_dir/nixos-record.cancel"
      lock_file="$runtime_dir/nixos-record.lock"
      ready_timeout_ticks=75
      log_file="/dev/null"
      if [[ ''${NIXOS_SCREENRECORD_DEBUG:-false} == "true" ]]; then
        log_file="$runtime_dir/nixos-record.log"
      fi

      audio_mode="system"
      mic_device="default_input"
      webcam="false"
      webcam_device=""
      region_arg=""
      resolution_arg=""
      fullscreen="false"
      pick_region="false"
      stop_only="false"
      status_only="false"
      list_mics="false"

      for arg in "$@"; do
        case "$arg" in
          --audio=*)
            audio_mode="''${arg#*=}"
            ;;
          --with-desktop-audio)
            audio_mode="system"
            ;;
          --with-microphone-audio)
            audio_mode="mic_and_system"
            ;;
          --without-microphone-audio)
            audio_mode="system"
            ;;
          --no-audio)
            audio_mode="none"
            ;;
          --mic-device=*)
            mic_device="''${arg#*=}"
            ;;
          --with-webcam)
            webcam="true"
            ;;
          --webcam-device=*)
            webcam_device="''${arg#*=}"
            ;;
          --region=*)
            region_arg="''${arg#*=}"
            ;;
          --resolution=*)
            resolution_arg="''${arg#*=}"
            ;;
          --fullscreen)
            fullscreen="true"
            ;;
          --pick)
            pick_region="true"
            ;;
          --stop-recording)
            stop_only="true"
            ;;
          --status)
            status_only="true"
            ;;
          --list-mics)
            list_mics="true"
            ;;
        esac
      done

      if [[ $list_mics == "true" ]]; then
        gpu-screen-recorder --list-audio-devices 2>/dev/null \
          | grep -v '^default_output|' \
          | grep -v '^default_input|' \
          | grep -v '\.monitor' \
          || true
        exit 0
      fi

      is_recorder_pid() {
        local pid="$1" stat_line="" state="" tok="" i=0 base=""
        [[ $pid =~ ^[0-9]+$ && -r /proc/$pid/cmdline ]] || return 1
        if [[ -r /proc/$pid/stat ]]; then
          stat_line=$(<"/proc/$pid/stat")
          state="''${stat_line##*) }"
          [[ ''${state:0:1} != "Z" ]] || return 1
        fi
        while IFS= read -r -d "" tok && ((i < 2)); do
          base="''${tok##*/}"
          case "$base" in
            gpu-screen-recorder|.gpu-screen-recorder-wrapped|wf-recorder|.wf-recorder-wrapped)
              return 0
              ;;
          esac
          i=$((i + 1))
        done <"/proc/$pid/cmdline"
        return 1
      }

      find_recorder_pids() {
        local pid
        if [[ -f $rec_pid_file ]]; then
          pid=$(<"$rec_pid_file")
          if is_recorder_pid "$pid"; then
            printf '%s\n' "$pid"
            return 0
          fi
          return 1
        fi

        local found=1
        while read -r pid; do
          if is_recorder_pid "$pid"; then
            printf '%s\n' "$pid"
            found=0
          fi
        done < <(pgrep -f '(^|/)(gpu-screen-recorder|wf-recorder)( |$)' 2>/dev/null || true)
        return "$found"
      }

      screenrecording_active() {
        if find_recorder_pids >/dev/null 2>&1; then
          return 0
        fi
        if [[ -f $rec_pid_file ]]; then
          wf_audio_cleanup
          rm -f "$rec_pid_file"
        fi
        return 1
      }

      start_cancelled() {
        [[ -e $cancel_file ]]
      }

      cleanup_webcam() {
        local pid="" cmd=""
        if [[ -f $webcam_pid_file ]]; then
          pid=$(<"$webcam_pid_file")
          rm -f "$webcam_pid_file"
          if [[ $pid =~ ^[0-9]+$ && -r /proc/$pid/cmdline ]]; then
            cmd="$(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null || true)"
            if [[ $cmd == *"WebcamOverlay"* ]]; then
              kill "$pid" >/dev/null 2>&1 || true
            fi
          fi
        fi
      }

      wf_audio_cleanup() {
        [[ -f $pa_modules_file ]] || return 0
        # Unload in reverse order so loopbacks drop before the null sink they feed.
        local mod_id
        while read -r mod_id; do
          [[ -n $mod_id ]] && pactl unload-module "$mod_id" >/dev/null 2>&1 || true
        done < <(tac "$pa_modules_file" 2>/dev/null || true)
        rm -f "$pa_modules_file"
      }

      wf_audio_unavailable() {
        notify-send -u critical "Screen Recording" "Recording without $1 audio ($1 source unavailable)." >/dev/null 2>&1 || true
      }

      wf_audio_device() {
        local sink="" source="" mod_id=""
        local want_desktop="false" want_mic="false"

        case "$audio_mode" in
          none)
            return 0
            ;;
          mic)
            want_mic="true"
            ;;
          mic_and_system)
            want_desktop="true"
            want_mic="true"
            ;;
          *)
            want_desktop="true"
            ;;
        esac

        if [[ $want_desktop == "true" ]]; then
          sink="$(pactl get-default-sink 2>/dev/null || true)"
        fi
        if [[ $want_mic == "true" ]]; then
          if [[ -n $mic_device && $mic_device != "default_input" ]]; then
            source="$mic_device"
          else
            source="$(pactl get-default-source 2>/dev/null || true)"
          fi
          # With no default source pactl answers its own placeholder, never nothing.
          [[ $source == "@DEFAULT_SOURCE@" ]] && source=""
        fi

        if [[ -n $sink && -n $source ]]; then
          if mod_id="$(pactl load-module module-null-sink sink_name=nixos_screenrec sink_properties=device.description=nixos_screenrec 2>/dev/null)"; then
            printf '%s\n' "$mod_id" >"$pa_modules_file"
            if mod_id="$(pactl load-module module-loopback source="''${sink}.monitor" sink=nixos_screenrec latency_msec=20 2>/dev/null)"; then
              printf '%s\n' "$mod_id" >>"$pa_modules_file"
            else
              sink=""
            fi
            if mod_id="$(pactl load-module module-loopback source="$source" sink=nixos_screenrec latency_msec=20 2>/dev/null)"; then
              printf '%s\n' "$mod_id" >>"$pa_modules_file"
            else
              source=""
            fi
            if [[ -n $sink && -n $source ]]; then
              printf '%s\n' "nixos_screenrec.monitor"
              return 0
            fi
            wf_audio_cleanup
          else
            # No null sink to mix into: keep desktop audio only.
            source=""
          fi
        fi

        [[ $want_desktop == "true" && -z $sink ]] && wf_audio_unavailable "desktop"
        [[ $want_mic == "true" && -z $source ]] && wf_audio_unavailable "microphone"

        if [[ -n $sink ]]; then
          printf '%s\n' "''${sink}.monitor"
        elif [[ -n $source ]]; then
          printf '%s\n' "$source"
        fi
      }

      cap_resolution() {
        local width="$1" height="$2"
        [[ $width =~ ^[0-9]+$ && $height =~ ^[0-9]+$ ]] || return 0

        if ((height > width)); then
          if ((width > 2160 || height > 3840)); then
            printf '%s\n' "2160x3840"
          fi
        elif ((width > 3840 || height > 2160)); then
          printf '%s\n' "3840x2160"
        fi
      }

      default_resolution() {
        local monitor="''${1:-}" width="" height="" capped=""
        if ! command -v hyprctl >/dev/null 2>&1; then
          printf '%s\n' "0x0"
          return 0
        fi
        read -r width height < <(
          hyprctl monitors -j 2>/dev/null | jq -r --arg name "$monitor" '
            first(.[] | select(if $name != "" then .name == $name else .focused == true end)) |
            if . == null then ""
            elif ((.transform // 0) % 2) == 1 then "\(.height) \(.width)"
            else "\(.width) \(.height)" end
          ' || true
        )
        capped="$(cap_resolution "''${width:-}" "''${height:-}")"
        printf '%s\n' "''${capped:-0x0}"
      }

      # Cap a region whose physical pixel size exceeds 4K so gpu-screen-recorder stays
      # on hardware H.264 instead of switching to HEVC. Smaller regions omit -s so they
      # are recorded at native pixels without upscaling.
      region_resolution() {
        [[ $1 =~ ^([0-9]+)x([0-9]+)\+(-?[0-9]+)\+(-?[0-9]+)$ ]] || return 0
        local rw="''${BASH_REMATCH[1]}" rh="''${BASH_REMATCH[2]}" rx="''${BASH_REMATCH[3]}" ry="''${BASH_REMATCH[4]}"
        command -v hyprctl >/dev/null 2>&1 || return 0
        local width="" height=""
        read -r width height < <(
          hyprctl monitors -j 2>/dev/null | jq -r \
            --argjson rw "$rw" --argjson rh "$rh" --argjson rx "$rx" --argjson ry "$ry" '
            . as $monitors |
            [ $monitors[] |
              select((.mirrorOf // "none") == "none") |
              (((.transform // 0) % 2) == 1) as $rot |
              (if $rot then .height else .width end / (.scale // 1)) as $mw |
              (if $rot then .width else .height end / (.scale // 1)) as $mh |
              select(.x < ($rx + $rw) and (.x + $mw) > $rx and .y < ($ry + $rh) and (.y + $mh) > $ry) |
              (.scale // 1)
            ] | (max // ([ $monitors[] | select(.focused == true) | (.scale // 1) ] | first) // 1) as $s |
            "\($rw * $s | round) \($rh * $s | round)"
          ' || true
        )
        cap_resolution "''${width:-}" "''${height:-}"
      }

      screenrecording_needs_cpu_encoder() {
        # AMD Polaris GPUs can hang their VCE 3.4 encode ring mid-recording.
        # Read vendor/device IDs from sysfs — never invoke lspci, which wakes
        # a suspended dGPU.
        local polaris=(
          0x67c0 0x67c1 0x67c2 0x67c4 0x67c7 0x67c8 0x67c9 0x67ca 0x67cc 0x67cf 0x67d0 0x67d4 0x67df 0x6fdf
          0x67e0 0x67e1 0x67e3 0x67e7 0x67e8 0x67e9 0x67eb 0x67ef 0x67ff
          0x6980 0x6981 0x6985 0x6986 0x6987 0x698f 0x6995 0x6997 0x699f
          0x694c 0x694e 0x694f
        )
        local device vendor="" id=""

        for device in "''${NIXOS_PCI_DEVICES_PATH:-/sys/bus/pci/devices}"/*; do
          [[ -r $device/vendor && -r $device/device ]] || continue
          read -r vendor <"$device/vendor" || continue
          read -r id <"$device/device" || continue
          vendor="''${vendor,,}"
          id="''${id,,}"
          if [[ $vendor == "0x1002" && " ''${polaris[*]} " == *" $id "* ]]; then
            return 0
          fi
        done

        return 1
      }

      recorder_backends() {
        local backend found="false"

        for backend in gpu-screen-recorder wf-recorder; do
          if command -v "$backend" >/dev/null 2>&1; then
            printf '%s\n' "$backend"
            found="true"
          fi
        done

        if [[ $found == "false" ]]; then
          printf '%s\n' "gpu-screen-recorder"
        fi
      }

      pick_region_interactive() {
        local sel_file sel_pid="" sel=""
        sel_file="$(mktemp -p "$runtime_dir" nixos-record-sel.XXXXXX)"
        slurp >"$sel_file" 2>/dev/null 9>&- &
        sel_pid=$!

        while kill -0 "$sel_pid" 2>/dev/null; do
          if start_cancelled; then
            kill "$sel_pid" 2>/dev/null || true
            wait "$sel_pid" 2>/dev/null || true
            rm -f "$sel_file"
            return 1
          fi
          sleep 0.1
        done

        if ! wait "$sel_pid" 2>/dev/null; then
          rm -f "$sel_file"
          return 1
        fi

        sel="$(<"$sel_file")"
        rm -f "$sel_file"
        [[ $sel =~ ^(-?[0-9]+),(-?[0-9]+)[[:space:]]([0-9]+)x([0-9]+)$ ]] || return 1
        printf '%s\n' "region:''${BASH_REMATCH[3]}x''${BASH_REMATCH[4]}+''${BASH_REMATCH[1]}+''${BASH_REMATCH[2]}"
      }

      end_launched_recorder() {
        local pid="$1" waited=0 stat_line="" state=""
        kill "$pid" 2>/dev/null || true
        while ((waited < 20)); do
          [[ -r /proc/$pid/stat ]] || break
          stat_line=$(<"/proc/$pid/stat")
          state="''${stat_line##*) }"
          [[ ''${state:0:1} != "Z" ]] || break
          sleep 0.1
          waited=$((waited + 1))
        done
        kill -KILL "$pid" 2>/dev/null || true
        wait "$pid" 2>/dev/null || true
      }

      start_webcam_overlay() {
        cleanup_webcam
        local dev="$webcam_device"
        if [[ -z $dev ]]; then
          dev="$(v4l2-ctl --list-devices 2>/dev/null | grep -m1 '/dev/video' | tr -d '[:space:]' || true)"
        fi
        if [[ -z $dev ]]; then
          notify-send "Screen Recording" "No webcam device found" >/dev/null 2>&1 || true
          return 0
        fi

        local scale="1" target_width
        if command -v hyprctl >/dev/null 2>&1; then
          scale="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .scale' | head -n 1 || echo "1")"
        fi
        target_width="$(awk -v s="''${scale:-1}" 'BEGIN { printf "%.0f", 360 * s }')"

        ffplay -f v4l2 -framerate 30 "$dev" \
          -vf "crop=iw/2:ih,scale=''${target_width}:-1" \
          -window_title "WebcamOverlay" \
          -noborder -loglevel quiet 9>&- >/dev/null 2>&1 &
        printf '%s\n' "$!" >"$webcam_pid_file"
      }

      rec_pid=""
      launch_wf_recorder() {
        local target="$1" filename="$2"
        local geom_args=() monitor="" x=0 y=0

        case "$target" in
          monitor:*)
            monitor="''${target#monitor:}"
            geom_args=(-o "$monitor")
            ;;
          region:*)
            [[ ''${target#region:} =~ ^([0-9]+)x([0-9]+)\+(-?[0-9]+)\+(-?[0-9]+)$ ]] || return 1
            x="''${BASH_REMATCH[3]}"
            y="''${BASH_REMATCH[4]}"
            geom_args=(-g "$x,$y ''${BASH_REMATCH[1]}x''${BASH_REMATCH[2]}")
            ;;
          *)
            return 1
            ;;
        esac

        local eff_res="$resolution_arg"
        if [[ -z $eff_res ]]; then
          if [[ $target == monitor:* ]]; then
            eff_res="$(default_resolution "$monitor")"
          else
            eff_res="$(region_resolution "''${target#region:}")"
          fi
        fi

        if [[ -n $eff_res && $eff_res != "0x0" ]]; then
          [[ $eff_res =~ ^[1-9][0-9]*x[1-9][0-9]*$ ]] || return 1
          local width="''${eff_res%x*}" height="''${eff_res#*x}" rotated="0"
          [[ $width != "1" && $height != "1" ]] || return 1
          if command -v hyprctl >/dev/null 2>&1; then
            rotated="$(
              hyprctl monitors -j 2>/dev/null | jq -er --arg name "$monitor" --argjson x "$x" --argjson y "$y" '
                first(.[] | ((.transform // 0) % 2) as $rot |
                  select(if $name != "" then .name == $name else
                    (.mirrorOf // "none") == "none" and .x <= $x and .y <= $y and
                    ($x - .x) * (.scale // 1) < (if $rot == 1 then .height else .width end) and
                    ($y - .y) * (.scale // 1) < (if $rot == 1 then .width else .height end)
                  end) | $rot)
              ' || echo "0"
            )"
          fi
          if ((rotated)); then
            local swap="$width"
            width="$height"
            height="$swap"
          fi
          local factor="min(1,min($width/iw,$height/ih))"
          geom_args+=(-F "scale='max(2,2*trunc(iw*$factor/2))':'max(2,2*trunc(ih*$factor/2))'")
        fi

        local audio_args=() dev=""
        dev="$(wf_audio_device)"
        [[ -n $dev ]] && audio_args=(--audio="$dev")

        # -r 60 caps high-refresh panels; -R 48000 prevents 96 kHz AAC playback bugs;
        # -D captures every frame so SIGINT exits promptly even on a static screen.
        wf-recorder "''${geom_args[@]}" -D -r 60 -R 48000 "''${audio_args[@]}" -f "$filename" 9>&- 2>>"$log_file" &
        rec_pid=$!
      }

      finalize_recording() {
        local latest="$1"
        [[ -f $latest ]] || return 0

        # Re-encode only when the first GOP contains discardable warmup packets;
        # clean recordings stay on the fast stream-copy path.
        local video_codec=(-c:v copy)
        if ffprobe -v error -select_streams v:0 -read_intervals %+0.2 -show_entries packet=flags -of csv=p=0 "$latest" 2>/dev/null | grep -q D; then
          video_codec=(-c:v libx264 -preset veryfast -crf 20)
        fi

        # Only seek past warmup frames when re-encoding; input seeking before -i
        # with -c:v copy snaps to the next keyframe and drops up to a full GOP.
        local args=(-y -i "$latest")
        if [[ ''${video_codec[1]} != "copy" ]]; then
          args+=(-ss 0.1)
        fi
        args+=("''${video_codec[@]}" -movflags +faststart)
        if ffprobe -v error -select_streams a -show_entries stream=codec_type -of csv=p=0 "$latest" 2>/dev/null | grep -q audio; then
          # Hard-mute the first 400ms to drop the PipeWire capture-open pop, then
          # apply a 50ms fade-in before loudnorm. loudnorm outputs 192 kHz internally,
          # so -ar 48000 keeps the AAC track at 48 kHz.
          args+=(-ar 48000 -af "volume=enable='lt(t,0.4)':volume=0,afade=t=in:st=0.4:d=0.05,loudnorm=I=-14:TP=-1.5:LRA=11")
        fi

        local processed="''${latest%.mp4}-processed.mp4"
        if ffmpeg "''${args[@]}" "$processed" -loglevel quiet 2>/dev/null; then
          mv "$processed" "$latest"
        else
          rm -f "$processed"
        fi
      }

      recording_details() {
        local file="$1" seconds="" bytes=0 size=""
        seconds="$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$file" 2>/dev/null || true)"
        bytes="$(stat -c %s "$file" 2>/dev/null || echo 0)"
        size="$(awk -v b="$bytes" 'BEGIN {
          split("B KB MB GB", unit); i = 1
          while (b >= 1000 && i < 4) { b /= 1000; i++ }
          printf(i == 1 ? "%d %s\n" : "%.1f %s\n", b, unit[i])
        }')"
        if [[ $seconds =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
          local whole mins secs
          whole="$(LC_ALL=C printf '%.0f' "$seconds")"
          mins=$((whole / 60))
          secs=$((whole % 60))
          printf '%d:%02d · %s' "$mins" "$secs" "$size"
        else
          printf '%s' "$size"
        fi
      }

      stop_screenrecording() {
        local pids=() pid
        while read -r pid; do
          [[ -n $pid ]] && pids+=("$pid")
        done < <(find_recorder_pids || true)

        for pid in "''${pids[@]}"; do
          kill -INT "$pid" 2>/dev/null || true
        done

        local count=0 still_running="false"
        while ((count < 50)); do
          still_running="false"
          for pid in "''${pids[@]}"; do
            if is_recorder_pid "$pid"; then
              still_running="true"
              break
            fi
          done
          [[ $still_running == "false" ]] && break
          sleep 0.1
          count=$((count + 1))
        done

        cleanup_webcam
        wf_audio_cleanup

        if [[ $still_running == "true" ]]; then
          for pid in "''${pids[@]}"; do
            kill -KILL "$pid" 2>/dev/null || true
          done
          notify-send -u critical "Screen Recording" "Recorder did not exit cleanly and was killed." >/dev/null 2>&1 || true
          rm -f "$state_file" "$rec_pid_file"
          return 1
        fi

        local saved_path=""
        if [[ -f $state_file ]]; then
          saved_path="$(<"$state_file")"
        fi

        if [[ -n $saved_path && -f $saved_path ]]; then
          finalize_recording "$saved_path"
          local details
          details="$(recording_details "$saved_path")"
          notify-send "Screen Recording" "Saved ($details): $saved_path" >/dev/null 2>&1 || true
          printf '%s\n' "$saved_path"
        else
          notify-send "Screen Recording" "Recording stopped" >/dev/null 2>&1 || true
        fi

        rm -f "$state_file" "$rec_pid_file"
      }

      start_screenrecording() {
        rm -f "$rec_pid_file"

        local out_dir="''${NIXOS_SCREENRECORD_DIR:-''${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings}"
        mkdir -p "$out_dir" || return 1
        local base_name out_file suffix=2
        base_name="recording-$(date +'%Y-%m-%d_%H-%M-%S')"
        out_file="$out_dir/''${base_name}.mp4"
        while [[ -e $out_file ]]; do
          out_file="$out_dir/''${base_name}-''${suffix}.mp4"
          suffix=$((suffix + 1))
        done

        local target="portal"
        local capture_args=()
        if [[ $pick_region == "true" ]]; then
          target="$(pick_region_interactive)" || return 1
          start_cancelled && return 1
        elif [[ -n $region_arg ]]; then
          if [[ $region_arg =~ ^[0-9]+x[0-9]+\+-?[0-9]+\+-?[0-9]+$ ]]; then
            target="region:$region_arg"
          else
            target="monitor:$region_arg"
          fi
        elif [[ $fullscreen == "true" ]] || command -v hyprctl >/dev/null 2>&1; then
          local mon=""
          mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
          if [[ -n $mon ]]; then
            target="monitor:$mon"
          fi
        fi

        case "$target" in
          portal)
            capture_args=(-w portal -s "''${resolution_arg:-$(default_resolution)}")
            ;;
          monitor:*)
            local mon_name="''${target#monitor:}"
            capture_args=(-w "$mon_name" -s "''${resolution_arg:-$(default_resolution "$mon_name")}")
            ;;
          region:*)
            local region="''${target#region:}"
            local res="''${resolution_arg:-$(region_resolution "$region")}"
            capture_args=(-w "$region")
            [[ -n $res ]] && capture_args+=(-s "$res")
            ;;
        esac

        if [[ $webcam == "true" ]]; then
          start_webcam_overlay
        fi
        start_cancelled && return 1

        local backend pid=""
        for backend in $(recorder_backends); do
          [[ $backend == "wf-recorder" && $target == "portal" ]] && continue
          printf '===== %s args: %s backend: %s target: %s =====\n' "$(date '+%F %T')" "$*" "$backend" "$target" >>"$log_file"

          if [[ $backend == "wf-recorder" ]]; then
            launch_wf_recorder "$target" "$out_file" || continue
            pid="$rec_pid"
          else
            local audio_args=() encoder_args=()
            if screenrecording_needs_cpu_encoder; then
              encoder_args=(-encoder cpu)
            fi

            case "$audio_mode" in
              none)
                audio_args=()
                ;;
              mic)
                audio_args=(-a "''${mic_device:-default_input}" -ac aac)
                ;;
              mic_and_system)
                audio_args=(-a "default_output|''${mic_device:-default_input}" -ac aac)
                ;;
              *)
                if gpu-screen-recorder --list-audio-devices 2>/dev/null | grep -q '^default_output|'; then
                  audio_args=(-a default_output -ac aac)
                fi
                ;;
            esac

            gpu-screen-recorder "''${capture_args[@]}" "''${encoder_args[@]}" -k auto -f 60 -fm cfr -fallback-cpu-encoding yes -o "$out_file" "''${audio_args[@]}" 9>&- 2>>"$log_file" &
            pid=$!
          fi

          local ticks=0
          while kill -0 "$pid" 2>/dev/null && [[ ! -f $out_file ]]; do
            start_cancelled && break
            if [[ $target != "portal" ]] && ((ticks >= ready_timeout_ticks)); then
              end_launched_recorder "$pid"
              wf_audio_cleanup
              rm -f "$out_file"
              continue 2
            fi
            sleep 0.2
            ticks=$((ticks + 1))
          done

          if start_cancelled; then
            end_launched_recorder "$pid"
            wf_audio_cleanup
            rm -f "$out_file"
            return 1
          fi

          if kill -0 "$pid" 2>/dev/null; then
            printf '%s\n' "$pid" >"$rec_pid_file"
            printf '%s\n' "$out_file" >"$state_file"
            notify-send "Screen Recording" "Started recording ($target · $audio_mode · $backend)" >/dev/null 2>&1 || true
            return 0
          fi

          wf_audio_cleanup
          rm -f "$out_file"
        done

        return 1
      }

      # Serialize state changes across invocations; background children close fd 9.
      # Status queries stay read-only so an open picker never stalls the bar.
      {
        if [[ $status_only == "true" ]]; then
          if flock -n 9; then
            screenrecording_active
          else
            find_recorder_pids >/dev/null 2>&1
          fi
        else
          # Re-triggering while a start is still picking or launching cancels
          # that start instead of queueing a second recording behind it.
          if ! flock -w 1 9; then
            : >"$cancel_file"
            starter=""
            [[ -r $starting_file ]] && starter=$(<"$starting_file")
            if [[ $starter =~ ^[0-9]+$ ]] && kill -0 "$starter" 2>/dev/null; then
              exit 0
            fi
            flock 9 || exit 1
            [[ -e $cancel_file ]] || exit 0
            rm -f "$cancel_file"
          fi

          if screenrecording_active; then
            stop_screenrecording
          elif [[ $stop_only == "true" ]]; then
            cleanup_webcam
            exit 1
          else
            rm -f "$cancel_file"
            printf '%s\n' "$$" >"$starting_file"
            if start_screenrecording "$@"; then
              rm -f "$starting_file"
              # Cancelled right after PID and output path were saved.
              if start_cancelled; then
                saved_pid=""
                saved_out=""
                [[ -r $rec_pid_file ]] && saved_pid=$(<"$rec_pid_file")
                [[ -r $state_file ]] && saved_out=$(<"$state_file")
                [[ -n $saved_pid ]] && end_launched_recorder "$saved_pid"
                wf_audio_cleanup
                cleanup_webcam
                [[ -n $saved_out ]] && rm -f "$saved_out"
                rm -f "$rec_pid_file" "$state_file" "$cancel_file"
                exit 1
              fi
            else
              rm -f "$starting_file"
              wf_audio_cleanup
              cleanup_webcam
              rm -f "$cancel_file"
              exit 1
            fi
          fi
        fi
      } 9>>"$lock_file"
    '';
  };
in {
  home.packages = [nixosRecord];
}
