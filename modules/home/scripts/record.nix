{pkgs, ...}: let
  nixosRecord = pkgs.writeShellApplication {
    name = "nixos-record";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gpu-screen-recorder
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
    ];
    text = ''
      state_file="''${XDG_RUNTIME_DIR:-/tmp}/nixos-record.file"

      if pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1; then
        pkill -SIGINT -f '(^|/)gpu-screen-recorder( |$)' || true
        for _ in $(seq 1 20); do
          pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1 || break
          sleep 0.1
        done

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
        exit 0
      fi

      out_dir="''${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings"
      mkdir -p "$out_dir"
      out_file="$out_dir/recording-$(date +'%Y-%m-%d_%H-%M-%S').mp4"

      target="portal"
      if command -v hyprctl >/dev/null 2>&1; then
        mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        if [ -n "$mon" ]; then
          target="$mon"
        fi
      fi

      audio_args=()
      if gpu-screen-recorder --list-audio-devices 2>/dev/null | grep -q '^default_output|'; then
        audio_args=(-a default_output)
      fi

      printf '%s\n' "$out_file" > "$state_file"
      notify-send "Screen Recording" "Started recording ($target)" || true
      exec gpu-screen-recorder -w "$target" -f 60 "''${audio_args[@]}" -o "$out_file"
    '';
  };
in {
  home.packages = [nixosRecord];
}
