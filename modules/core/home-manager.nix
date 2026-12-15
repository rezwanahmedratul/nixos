{
  config,
  inputs,
  self,
  ...
}: {
  home-manager = {
    useGlobalPkgs = true;
    useUserPackages = true;
    backupFileExtension = "backup";
    extraSpecialArgs = {
      inherit inputs self;
    };
    users.${config.nixos.user} = {
      imports = [../home];
    };
  };
}
