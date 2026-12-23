{
  lib,
  pkgs,
  pkgsWithOverlay,
  wallpaper,
}: let
  common = import ./quickshell/common.nix {
    inherit lib pkgs pkgsWithOverlay wallpaper;
  };
in {
  quickshell-lint = import ./quickshell/lint.nix common;
  quickshell-ipc = import ./quickshell/ipc.nix common;
  quickshell-ppd-todo = import ./quickshell/ppd-todo.nix common;
  quickshell-clipboard = import ./quickshell/clipboard.nix common;
  quickshell-style-config = import ./quickshell/style-config.nix common;
}
