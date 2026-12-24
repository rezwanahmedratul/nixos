{config, ...}: {
  imports = [
    ./host-context.nix
    ./apps
    ./cli
    ./scripts
    ./media.nix
    ./toolchains.nix
    ./desktop-shell
    ./vicinae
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
    username = config.desktop.host.user;
    homeDirectory = "/home/${config.desktop.host.user}";
    stateVersion = config.desktop.host.home.stateVersion;
  };
}
