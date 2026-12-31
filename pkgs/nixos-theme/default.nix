{
  lib,
  stdenv,
  makeWrapper,
  matugen,
  jq,
  coreutils,
  findutils,
  util-linux,
  procps,
  bash,
  gnugrep,
  stateLib ? (import ../../lib/state.nix {inherit lib;}),
}: let
  targets = stateLib.targets;
  generatedTargets = stateLib.generatedTargets;
  requiredTemplates = lib.unique (map (t: t.template) targets);
  matugenConfigTemplate = builtins.toFile "nixos-theme-config.toml.in" (stateLib.matugenConfigText "@templatesDir@");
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
            mkdir -p "$out/bin" "$shareDir/templates"

            cp -r templates/* "$shareDir/templates/"

            for tpl in ${lib.concatStringsSep " " (map lib.escapeShellArg requiredTemplates)}; do
              if [ ! -f "$shareDir/templates/$tpl" ]; then
                echo "nixos-theme: template '$tpl' missing from $shareDir/templates" >&2
                exit 1
              fi
            done

            substitute ${matugenConfigTemplate} "$shareDir/config.toml" \
              --replace-fail "@templatesDir@" "$shareDir/templates"

            cat >> "$shareDir/config.toml" <<'EOF'

      [config.custom_colors]
      success = { color = "#4caf50", blend = true }
      warning = { color = "#e6a82e", blend = true }
      ansi_green = { color = "#4caf50", blend = true }
      ansi_magenta = { color = "#b465c7", blend = true }
      ansi_cyan = { color = "#2ea8b5", blend = true }
      EOF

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
        findutils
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
