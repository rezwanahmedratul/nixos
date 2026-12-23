{
  lib,
  stdenvNoCC,
}:
stdenvNoCC.mkDerivation {
  pname = "google-sans-flex";
  version = "1.0.0";

  src = ./.;

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 GoogleSansFlex.ttf "$out/share/fonts/truetype/GoogleSansFlex.ttf"
    install -Dm644 OFL-GoogleSansFlex.txt "$out/share/licenses/google-sans-flex/OFL.txt"
    runHook postInstall
  '';

  meta = {
    description = "Google Sans Flex variable font for the lucid Shell Style";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
