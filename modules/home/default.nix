{config, ...}: {
  imports = [
    ./host-context.nix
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
    username = config.rice.host.user;
    homeDirectory = "/home/${config.rice.host.user}";
    stateVersion = config.rice.host.home.stateVersion;
  };
}
