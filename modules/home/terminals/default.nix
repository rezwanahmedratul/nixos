{config, ...}: {
  imports = [
    ./alacritty.nix
    ./kitty.nix
    ./ghostty.nix
    ./tmux.nix
  ];

  home.sessionVariables.TERMINAL = config.desktop.host.terminal.default;
}
