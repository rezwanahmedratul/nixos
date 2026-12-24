{
  lib,
  buildGoModule,
  fetchFromGitHub,
}:
buildGoModule rec {
  pname = "quicky";
  version = "0-unstable-2026-12-05";

  src = fetchFromGitHub {
    owner = "hui1601";
    repo = "Quicky";
    rev = "c802dbfc42d98ba80940810271fd5355cdb7325b";
    hash = "sha256-5yDuwiV/U32MITOzL22Kc58H5cT00w5P5BD7SfDfB68=";
  };

  vendorHash = "sha256-9Sz9IunwJfrougoLgtus7oy2+f3mplaYr2mm6F0oyI4=";

  postPatch = ''
    mkdir -p cmd/qcy-daemon
    cp ${./qcy-daemon.go} cmd/qcy-daemon/main.go
  '';

  subPackages = ["cmd/quicky" "cmd/qcy-daemon"];

  # Hardware-free unit tests live in internal/ and lib/; we only build the CLI.
  doCheck = false;

  meta = {
    description = "CLI for controlling QCY Bluetooth earbuds on Linux over BLE GATT";
    homepage = "https://github.com/hui1601/Quicky";
    license = lib.licenses.wtfpl;
    platforms = lib.platforms.linux;
    mainProgram = "quicky";
  };
}
