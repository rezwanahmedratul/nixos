{osConfig, ...}: {
  imports = [
    ./hyprland
    ./theme
  ];

  home = {
    username = osConfig.nixos.user;
    homeDirectory = "/home/${osConfig.nixos.user}";
    stateVersion = osConfig.nixos.home.stateVersion;
  };
}
