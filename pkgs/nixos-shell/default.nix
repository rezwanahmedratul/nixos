{
  lib,
  stdenv,
}:
stdenv.mkDerivation {
  pname = "rice-shell";
  version = "0.1.0";

  src = lib.cleanSource ./src;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    shellDir="$out/share/nixos-rice/shell"
    mkdir -p "$shellDir"
    cp -r ./. "$shellDir/"

    runHook postInstall
  '';

  meta = {
    description = "Custom repo-native Quickshell Desktop Shell for nixos-rice";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
