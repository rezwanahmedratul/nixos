{
  inputs,
  lib,
  pkgs,
  pkgsWithOverlay,
  desktopLib,
  self,
  system,
}: let
  checkLib = import ./lib.nix {
    inherit inputs lib desktopLib self system;
  };
  inherit (checkLib) vmCfg physicalCfg nvidiaCfg hybridCfg sddmOverrideCfg;

  evalChecks = import ./eval {
    inherit lib pkgs self checkLib;
  };
in
  evalChecks
  // {
    formatting =
      pkgs.runCommand "formatting" {
        nativeBuildInputs = [pkgs.alejandra];
      } ''
        find ${self} -name '*.nix' \
          ! -path '${self}/example/*' \
          ! -path '${self}/graphify-out/*' \
          -exec alejandra --check {} +
        touch $out
      '';

    theme-engine-sandbox = import ./theme-engine.nix {
      inherit lib pkgs pkgsWithOverlay self vmCfg;
    };

    runtime-wiring = import ./runtime-wiring.nix {
      inherit lib pkgs pkgsWithOverlay self vmCfg;
    };

    hyprland-lua = import ./hyprland-lua.nix {
      inherit lib pkgs pkgsWithOverlay vmCfg physicalCfg nvidiaCfg hybridCfg;
      wallpaper = vmCfg.nixos.theme.wallpaper;
    };

    quickshell-qml = import ./quickshell.nix {
      inherit lib pkgs pkgsWithOverlay;
      wallpaper = vmCfg.nixos.theme.wallpaper;
    };

    login = import ./login.nix {
      inherit lib pkgs vmCfg physicalCfg sddmOverrideCfg;
    };
  }
