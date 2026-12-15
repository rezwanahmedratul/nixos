{config, ...}: {
  imports = [
    ./alacritty.nix
    ./kitty.nix
    ./ghostty.nix
    ./tmux.nix
  ];

  home.sessionVariables.TERMINAL = config.rice.host.terminal.default;
}
