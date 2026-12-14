{
  config,
  lib,
  ...
}: {
  users = {
    mutableUsers = lib.mkDefault true;
    users.${config.nixos.user} = {
      isNormalUser = true;
      extraGroups = [
        "wheel"
        "networkmanager"
        "video"
        "input"
      ];
    };
  };

  nix.settings.allowed-users = [config.nixos.user];
}
