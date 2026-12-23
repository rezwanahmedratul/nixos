{pkgs, ...}: let
  nixosRecord = pkgs.writeShellApplication {
    name = "nixos-record";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.ffmpeg
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
      pkgs.v4l-utils
    ];
    text = ''
      state_file="''${XDG_RUNTIME_DIR:-/tmp}/nixos-record.file"

      cleanup_webcam() {
        pkill -f "WebcamOverlay" >/dev/null 2>&1 || true
      }

      stop_recording() {
        pkill -SIGINT -f '(^|/)gpu-screen-recorder( |$)' || true
        for _ in $(seq 1 20); do
          pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1 || break
          sleep 0.1
        done

        cleanup_webcam

        saved_path=""
        if [ -f "$state_file" ]; then
          saved_path="$(cat "$state_file" 2>/dev/null || true)"
          rm -f "$state_file"
        fi

        if [ -n "$saved_path" ] && [ -f "$saved_path" ]; then
          notify-send "Screen Recording" "Saved: $saved_path" || true
        else
          notify-send "Screen Recording" "Recording stopped" || true
        fi
      }

      audio_mode="system"
      mic_device="default_input"
      webcam="false"
      webcam_device=""
      region_arg=""
      stop_only="false"
      list_mics="false"

      for arg in "$@"; do
        case "$arg" in
          --audio=*)
            audio_mode="''${arg#*=}"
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
          --stop-recording)
            stop_only="true"
            ;;
          --list-mics)
            list_mics="true"
            ;;
        esac
      done

      if [ "$list_mics" = "true" ]; then
        gpu-screen-recorder --list-audio-devices 2>/dev/null \
          | grep -v '^default_output|' \
          | grep -v '^default_input|' \
          | grep -v '\.monitor' \
          || true
        exit 0
      fi

      if pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1; then
        stop_recording
        exit 0
      fi

      if [ "$stop_only" = "true" ]; then
        cleanup_webcam
        exit 0
      fi

      start_webcam_overlay() {
        cleanup_webcam
        local dev="$webcam_device"
        if [ -z "$dev" ]; then
          dev="$(v4l2-ctl --list-devices 2>/dev/null | grep -m1 '/dev/video' | tr -d '[:space:]' || true)"
        fi
        if [ -z "$dev" ]; then
          notify-send "Screen Recording" "No webcam device found" || true
          return 0
        fi

        local scale="1"
        if command -v hyprctl >/dev/null 2>&1; then
          scale="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .scale' | head -n 1 || echo "1")"
        fi
        local target_width
        target_width="$(awk -v s="''${scale:-1}" 'BEGIN { printf "%.0f", 360 * s }')"

        ffplay -f v4l2 -framerate 30 "$dev" \
          -vf "crop=iw/2:ih,scale=''${target_width}:-1" \
          -window_title "WebcamOverlay" \
          -noborder -loglevel quiet >/dev/null 2>&1 &
      }

      out_dir="''${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings"
      mkdir -p "$out_dir"
      out_file="$out_dir/recording-$(date +'%Y-%m-%d_%H-%M-%S').mp4"

      target="portal"
      if [ -n "$region_arg" ]; then
        target="$region_arg"
      elif command -v hyprctl >/dev/null 2>&1; then
        mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        if [ -n "$mon" ]; then
          target="$mon"
        fi
      fi

      audio_args=()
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

      if [ "$webcam" = "true" ]; then
        start_webcam_overlay
      fi

      printf '%s\n' "$out_file" > "$state_file"
      notify-send "Screen Recording" "Started recording ($target · $audio_mode)" || true
      exec gpu-screen-recorder -w "$target" -f 60 "''${audio_args[@]}" -o "$out_file"
    '';
  };
in {
  home.packages = [nixosRecord];
}
