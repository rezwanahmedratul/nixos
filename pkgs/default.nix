{
  final,
  prev,
  inputs ? {},
}: {
  quickshell = final.callPackage ./quickshell {
    quickshell = prev.quickshell;
  };
  nixos-shell = final.callPackage ./nixos-shell {};
  nixos-theme = final.callPackage ./nixos-theme {
    stateLib = import ../lib/state.nix {inherit (final) lib;};
  };
  google-sans-flex = final.callPackage ./google-sans-flex {};
  quicky = final.callPackage ./quicky {};
}
