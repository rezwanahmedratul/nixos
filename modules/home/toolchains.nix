{
  config,
  lib,
  pkgs,
  ...
}:
lib.mkIf config.desktop.host.toolchains.enable {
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
    python3Packages.black
    python3Packages.flake8
    python3Packages.mypy
    python3Packages.pip
    python3Packages.requests
    python3Packages.setuptools
    python3Packages.virtualenv
    qt6.qtdeclarative
    rustc
    rustfmt
    uv
  ];
}
