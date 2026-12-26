{pkgs, ...}: let
  nixosCaptureQr = pkgs.writeShellApplication {
    name = "nixos-capture-qr";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.grim
      pkgs.hyprpicker
      pkgs.libnotify
      pkgs.slurp
      pkgs.wl-clipboard
      pkgs.zbar
    ];
    text = ''
      selection=""
      output=""

      while (($# > 0)); do
        case "$1" in
          --geometry=*)
            selection="''${1#*=}"
            ;;
          --geometry | -g)
            shift
            selection="''${1:-}"
            ;;
          --output=*)
            output="''${1#*=}"
            ;;
          --output | -o)
            shift
            output="''${1:-}"
            ;;
        esac
        shift || true
      done

      freeze_pid=""
      cleanup_freeze() {
        if [[ -n $freeze_pid ]]; then
          kill "$freeze_pid" 2>/dev/null || true
        fi
      }
      trap cleanup_freeze EXIT

      if [[ -z $selection && -z $output ]]; then
        # Keep hyprpicker alive until after grim captures so the screenshot sees
        # the frozen frame rather than live content shifting during teardown.
        hyprpicker -r -z >/dev/null 2>&1 &
        freeze_pid=$!
        sleep 0.1

        selection="$(slurp 2>/dev/null || true)"
        [[ -n $selection ]] || exit 0
      fi

      grim_args=()
      if [[ -n $selection ]]; then
        grim_args+=(-g "$selection")
      elif [[ -n $output ]]; then
        grim_args+=(-o "$output")
      fi

      # Decode QR codes only so dense UI content never false-positives as an
      # EAN/Code 39 barcode and overwrites the clipboard.
      result="$(grim "''${grim_args[@]}" - | zbarimg -q --raw -Sdisable -Sqrcode.enable - 2>/dev/null || true)"
      if [[ -z $result ]]; then
        notify-send -u critical "QR Code" "No QR code found in selected region." >/dev/null 2>&1 || true
        exit 1
      fi

      # Mark copied payload sensitive so 2FA secrets (e.g. otpauth://) stay out
      # of clipboard history, notifications, and stdout/journal logs.
      printf '%s' "$result" | wl-copy --sensitive
      notify-send -u low "QR Code" "QR code copied (sensitive)" >/dev/null 2>&1 || true
    '';
  };
in {
  home.packages = [nixosCaptureQr];
}
