{
  description = "nixos: Multi-profile NixOS + Hyprland + Quickshell Material You configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Deliberately does NOT follow root nixpkgs so shared-nixpkgs hits Numtide binary cache.
    llm-agents.url = "github:numtide/llm-agents.nix";

    # Deliberately does NOT follow root nixpkgs so Vicinae hits vicinae.cachix.org.
    vicinae.url = "github:vicinaehq/vicinae";

    vicinae-extensions = {
      url = "github:vicinaehq/extensions";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nix-flatpak.url = "github:gmodena/nix-flatpak?ref=latest";

    qylock = {
      url = "github:Darkkal44/qylock";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake/beta";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };

    ghee = {
      url = "git+https://codeberg.org/justaguylinux/ghee.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    fprint-tui = {
      url = "git+https://github.com/rezwanahmedratul/fprint-tui.git";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    t3-flake = {
      url = "github:rezwanahmedratul/t3-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = {
    self,
    nixpkgs,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    lib = nixpkgs.lib;
    pkgs = nixpkgs.legacyPackages.${system};
    pkgsWithOverlay = import nixpkgs {
      inherit system;
      overlays = [self.overlays.default];
    };
    desktopLib = import ./lib {inherit lib;};

    hostEntries = builtins.readDir ./hosts;
    discoveredHosts = builtins.filter (
      name:
        hostEntries.${name}
        == "directory"
        && name != "default"
        && builtins.pathExists (./hosts + "/${name}/default.nix")
    ) (builtins.attrNames hostEntries);
  in {
    lib = desktopLib;

    overlays.default = import ./overlays {inherit inputs;};

    formatter.${system} = pkgs.alejandra;

    packages.${system} = {
      quickshell = pkgsWithOverlay.quickshell;
      nixos-shell = pkgsWithOverlay.nixos-shell;
      nixos-theme = pkgsWithOverlay.nixos-theme;
      vm-test = import ./checks/vm-test.nix {
        inherit inputs lib self;
        pkgs = pkgsWithOverlay;
      };
    };

    nixosConfigurations = builtins.listToAttrs (map (host: {
        name = host;
        value = desktopLib.mkHost {
          inherit inputs self system host;
        };
      })
      discoveredHosts);

    checks.${system} = import ./checks {
      inherit inputs lib pkgs pkgsWithOverlay desktopLib self system;
    };
  };
}
