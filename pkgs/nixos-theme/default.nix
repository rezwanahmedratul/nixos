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
  stateLib ? (import ../../lib/state.nix {inherit lib;}),
}: let
  targets = stateLib.targets;
  generatedTargets = stateLib.generatedTargets;
  requiredTemplates = lib.unique (map (t: t.template) targets);
  fixedPalettes = [
    "catppuccin-mocha"
    "gruvbox"
    "nightfox"
    "nord"
    "tokyo-night"
  ];
  matugenConfigTemplate = builtins.toFile "nixos-theme-config.toml.in" (stateLib.matugenConfigText "@templatesDir@");
  templateMapJson = builtins.toFile "nixos-theme-templates.json" (builtins.toJSON (map (t: {
      inherit (t) template output;
    })
    targets));
in
  stdenv.mkDerivation {
    pname = "nixos-theme";
    version = "0.1.0";

    src = ./.;

    nativeBuildInputs = [makeWrapper];

    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall

      shareDir="$out/share/nixos-theme"
      mkdir -p "$out/bin" "$shareDir/templates" "$shareDir/palettes"

      cp -r templates/* "$shareDir/templates/"
      cp -r palettes/* "$shareDir/palettes/"
      cp ${templateMapJson} "$shareDir/templates.json"

      for pal in ${lib.concatStringsSep " " (map lib.escapeShellArg fixedPalettes)}; do
        if [ ! -f "$shareDir/palettes/$pal.json" ]; then
          echo "nixos-theme: palette '$pal.json' missing from $shareDir/palettes" >&2
          exit 1
        fi
      done

      for tpl in ${lib.concatStringsSep " " (map lib.escapeShellArg requiredTemplates)}; do
        if [ ! -f "$shareDir/templates/$tpl" ]; then
          echo "nixos-theme: template '$tpl' missing from $shareDir/templates" >&2
          exit 1
        fi
      done

      substitute ${matugenConfigTemplate} "$shareDir/config.toml" \
        --replace-fail "@templatesDir@" "$shareDir/templates"

      for target in ${lib.concatStringsSep " " (map lib.escapeShellArg generatedTargets)}; do
        ${gnugrep}/bin/grep -qF "output_path = \"/$target\"" "$shareDir/config.toml" || {
          echo "nixos-theme: generatedTarget '$target' missing from config.toml" >&2
          exit 1
        }
      done

      substitute nixos-theme.sh "$out/bin/nixos-theme" \
        --replace-fail "@shareDir@" "$shareDir" \
        --replace-fail "@stateRootExpr@" ${lib.escapeShellArg stateLib.rootExpr} \
        --replace-fail "@generatedSubdir@" ${lib.escapeShellArg stateLib.subdirs.generated} \
        --replace-fail "@stateJsonFile@" ${lib.escapeShellArg stateLib.files.stateJson} \
        --replace-fail "@currentWallpaperFile@" ${lib.escapeShellArg stateLib.files.currentWallpaper} \
        --replace-fail "@generatedTargets@" ${lib.escapeShellArg (lib.concatStringsSep " " (map lib.escapeShellArg generatedTargets))}
      chmod 0755 "$out/bin/nixos-theme"

      wrapProgram "$out/bin/nixos-theme" \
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
      description = "Material You Theme Engine CLI wrapping matugen for nixos";
      mainProgram = "nixos-theme";
      platforms = lib.platforms.linux;
    };
  }
