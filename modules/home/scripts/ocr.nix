{pkgs, ...}: let
  ocrRegion = pkgs.writeShellScriptBin "ocr-region" ''
    set -euo pipefail
    img="$(mktemp --suffix=.png)"
    trap 'rm -f "$img"' EXIT

    region="$(${pkgs.slurp}/bin/slurp)"
    [ -n "$region" ] || exit 0

    ${pkgs.grim}/bin/grim -g "$region" "$img"
    ${pkgs.tesseract}/bin/tesseract "$img" stdout 2>/dev/null | ${pkgs.wl-clipboard}/bin/wl-copy
  '';
in {
  home.packages = [ocrRegion];
}
