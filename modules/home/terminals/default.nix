{osConfig, ...}: {
  imports = [
    ./alacritty.nix
    ./kitty.nix
    ./ghostty.nix
    ./tmux.nix
  ];

  home.sessionVariables.TERMINAL = osConfig.nixos.terminal.default;
}
