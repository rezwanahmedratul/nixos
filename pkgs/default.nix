{
  final,
  prev,
  inputs ? {},
}: {
  quickshell = final.callPackage ./quickshell {
    quickshell = prev.quickshell;
  };
  rice-shell = final.callPackage ./rice-shell {};
  rice-theme = final.callPackage ./rice-theme {
    stateLib = import ../lib/state.nix {inherit (final) lib;};
  };
}
