{lib}: {
  inputs,
  self,
  host ? null,
  system ? "x86_64-linux",
  extraModules ? [],
}:
inputs.nixpkgs.lib.nixosSystem {
  inherit system;
  specialArgs = {
    inherit inputs self;
  };
  modules =
    [
      ../modules/nixos
      inputs.home-manager.nixosModules.home-manager
      {
        nixpkgs.overlays = [self.overlays.default];
      }
    ]
    ++ lib.optional (host != null) ../hosts/${host}
    ++ extraModules;
}
