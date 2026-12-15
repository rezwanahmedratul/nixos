{
  lib,
  stdenv,
  makeWrapper,
  matugen,
  jq,
  coreutils,
  util-linux,
  procps,
  bash,
  gnugrep,
  generatedTargets ? (import ../../lib/state.nix {inherit lib;}).generatedTargets,
}:
stdenv.mkDerivation {
  pname = "rice-theme";
  version = "0.1.0";

  src = ./.;

  nativeBuildInputs = [makeWrapper];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    shareDir="$out/share/rice-theme"
    mkdir -p "$out/bin" "$shareDir/templates"

    cp -r templates/* "$shareDir/templates/"

    cat > "$shareDir/config.toml" <<EOF
    [config]

    [templates.colors_json]
    input_path = "$shareDir/templates/colors.json.tpl"
    output_path = "/colors.json"

    [templates.hyprland_colors]
    input_path = "$shareDir/templates/hyprland-colors.lua.tpl"
    output_path = "/hyprland-colors.lua"

    [templates.alacritty]
    input_path = "$shareDir/templates/alacritty.toml.tpl"
    output_path = "/alacritty.toml"

    [templates.kitty]
    input_path = "$shareDir/templates/kitty.conf.tpl"
    output_path = "/kitty.conf"

    [templates.ghostty]
    input_path = "$shareDir/templates/ghostty.tpl"
    output_path = "/ghostty"

    [templates.osc_colors]
    input_path = "$shareDir/templates/osc-colors.sh.tpl"
    output_path = "/osc-colors.sh"

    [templates.tmux_colors]
    input_path = "$shareDir/templates/tmux-colors.conf.tpl"
    output_path = "/tmux-colors.conf"

    [templates.nixvim_colors]
    input_path = "$shareDir/templates/nixvim-colors.lua.tpl"
    output_path = "/nixvim-colors.lua"

    [templates.gtk3_colors]
    input_path = "$shareDir/templates/gtk-colors.css.tpl"
    output_path = "/gtk3-colors.css"

    [templates.gtk4_colors]
    input_path = "$shareDir/templates/gtk-colors.css.tpl"
    output_path = "/gtk4-colors.css"

    [templates.qt6ct_colors]
    input_path = "$shareDir/templates/qt6ct-colors.conf.tpl"
    output_path = "/qt6ct-colors.conf"

    [templates.zen_colors]
    input_path = "$shareDir/templates/zen-colors.css.tpl"
    output_path = "/zen-colors.css"
    EOF

    for target in ${lib.concatStringsSep " " (map lib.escapeShellArg generatedTargets)}; do
      ${gnugrep}/bin/grep -qF "output_path = \"/$target\"" "$shareDir/config.toml" || {
        echo "rice-theme: generatedTarget '$target' missing from config.toml" >&2
        exit 1
      }
    done

    substitute rice-theme.sh "$out/bin/rice-theme" \
      --replace-fail "@shareDir@" "$shareDir" \
      --replace-fail "@generatedTargets@" ${lib.escapeShellArg (lib.concatStringsSep " " (map lib.escapeShellArg generatedTargets))}
    chmod 0755 "$out/bin/rice-theme"

    wrapProgram "$out/bin/rice-theme" \
      --prefix PATH : "${lib.makeBinPath [
      bash
      matugen
      jq
      coreutils
      util-linux
      procps
    ]}"

    runHook postInstall
  '';

  meta = {
    description = "Material You Theme Engine CLI wrapping matugen for nixos-rice";
    mainProgram = "rice-theme";
    platforms = lib.platforms.linux;
  };
}
