{
  lib,
  pkgs,
  ...
}: {
  home.packages = with pkgs; [
    cargo
    clang
    clippy
    cmake
    # Both gcc-wrapper and clang-wrapper ship bin/cpp; prefer gcc in home-manager-path.
    (lib.hiPrio gcc)
    gdb
    gnumake
    pkg-config
    python3
    rustc
    rustfmt
  ];
}
