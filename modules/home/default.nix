{config, ...}: {
  imports = [
    ./host-context.nix
    ./apps
    ./cli
    ./scripts
    ./media.nix
    ./toolchains.nix
    ./desktop-shell
    ./hyprland
    ./idle
    ./theme
    ./terminals
    ./editors/nixvim
    ./shell/zsh.nix
    ./toolkits
    ./browsers
    ./xdg.nix
  ];

  home = {
    username = config.rice.host.user;
    homeDirectory = "/home/${config.rice.host.user}";
    stateVersion = config.rice.host.home.stateVersion;
  };
}
