{osConfig, ...}: {
  imports = [
    ./ai.nix
    ./apps.nix
    ./desktop-shell
    ./hyprland
    ./idle
    ./theme
    ./terminals
    ./editors/nixvim.nix
    ./shell/zsh.nix
    ./toolkits
    ./browsers
    ./packages.nix
    ./xdg.nix
  ];

  home = {
    username = osConfig.nixos.user;
    homeDirectory = "/home/${osConfig.nixos.user}";
    stateVersion = osConfig.nixos.home.stateVersion;
  };
}
