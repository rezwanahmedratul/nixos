{...}: {
  imports = [
    ../../profiles/vm.nix
    ./hardware.nix
  ];

  nixos = {
    host = "vm";
    user = "ratul";
  };
}
