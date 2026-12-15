{lib, ...}: {
  imports = [
    ./graphics.nix
    ./intel.nix
    ./amd.nix
    ./nvidia.nix
    ./prime.nix
    ./vm.nix
  ];

  options.nixos.hardware.profile = lib.mkOption {
    type = lib.types.enum [
      "intel"
      "amd"
      "nvidia"
      "nvidia-laptop"
      "amd-nvidia-hybrid"
      "vm"
    ];
    description = "Active GPU and platform hardware Profile.";
  };
}
