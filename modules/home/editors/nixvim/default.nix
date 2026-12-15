{inputs, ...}: {
  imports = [
    inputs.nixvim.homeModules.nixvim
    ./options.nix
    ./plugins.nix
    ./lsp.nix
    ./keymaps.nix
    ./theme.nix
  ];

  programs.nixvim = {
    enable = true;
    nixpkgs.useGlobalPackages = true;
    viAlias = true;
    vimAlias = true;
  };
}
