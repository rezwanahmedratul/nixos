{pkgs, ...}: let
  ocrRegion = pkgs.writeShellApplication {
    name = "ocr-region";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.grim
      pkgs.libnotify
      pkgs.slurp
      pkgs.tesseract
      pkgs.wl-clipboard
    ];
    text = ''
      img="$(mktemp --suffix=.png)"
      trap 'rm -f "$img"' EXIT

      region="$(slurp 2>/dev/null || true)"
      [[ -n $region ]] || exit 0

      grim -g "$region" "$img"
      ocr_text="$(tesseract "$img" stdout 2>/dev/null || true)"
      if [[ -z ''${ocr_text//[[:space:]]/} ]]; then
        notify-send -u low "OCR" "No text detected in selected region." >/dev/null 2>&1 || true
        exit 1
      fi

      printf '%s' "$ocr_text" | wl-copy
      notify-send -u low "OCR" "Copied text to clipboard." >/dev/null 2>&1 || true
    '';
  };
in {
  home.packages = [ocrRegion];
}
