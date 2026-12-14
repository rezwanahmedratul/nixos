{
  lib,
  symlinkJoin,
  makeWrapper,
  quickshell,
  qt6,
}:
symlinkJoin {
  pname = "quickshell-wrapped";
  version = quickshell.version;

  paths = [quickshell];

  nativeBuildInputs = [makeWrapper];

  postBuild = ''
    for bin in qs quickshell; do
      if [ -e "$out/bin/$bin" ]; then
        wrapProgram "$out/bin/$bin" \
          --prefix QT_PLUGIN_PATH : "${lib.makeSearchPath "lib/qt-6/plugins" [
      qt6.qtimageformats
      qt6.qtwayland
    ]}" \
          --prefix QML2_IMPORT_PATH : "${lib.makeSearchPath "lib/qt-6/qml" [
      qt6.qt5compat
      qt6.qtwayland
    ]}" \
          --prefix QML_IMPORT_PATH : "${lib.makeSearchPath "lib/qt-6/qml" [
      qt6.qt5compat
      qt6.qtwayland
    ]}"
      fi
    done
  '';

  inherit (quickshell) meta;
}
