{...}: {
  imports = [
    ../../profiles/vm
    ./hardware.nix
  ];

  nixos = {
    host = "vm";
    user = "ratul";
  };
}
