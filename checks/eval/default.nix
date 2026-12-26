{
  lib,
  pkgs,
  self,
  checkLib,
}:
lib.mergeAttrsList [
  (import ./vm.nix {inherit lib pkgs self checkLib;})
  (import ./power-backends.nix {inherit lib pkgs checkLib;})
  (import ./secrets-containers.nix {inherit lib pkgs checkLib;})
  (import ./opt-ins.nix {inherit lib pkgs checkLib;})
  (import ./idle-security.nix {inherit lib pkgs checkLib;})
  (import ./firefly.nix {inherit lib pkgs self checkLib;})
  (import ./profiles.nix {inherit lib pkgs checkLib;})
  (import ./shell-style.nix {inherit lib pkgs checkLib;})
  (import ./system-polish.nix {inherit lib pkgs self checkLib;})
  (import ./swap.nix {inherit lib pkgs self checkLib;})
]
