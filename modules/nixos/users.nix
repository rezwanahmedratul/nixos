{
  config,
  lib,
  pkgs,
  ...
}: {
  users = {
    mutableUsers = lib.mkDefault true;
    users.${config.nixos.user} = {
      isNormalUser = true;
      shell = pkgs.zsh;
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
