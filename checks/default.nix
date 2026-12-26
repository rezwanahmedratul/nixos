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
  inherit (checkLib) vmCfg physicalCfg nvidiaCfg hybridCfg qylockOverrideCfg;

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

    login = import ./login.nix {
      inherit lib pkgs vmCfg physicalCfg qylockOverrideCfg;
    };

    hotspot-contract = import ./hotspot.nix {
      inherit lib pkgs self;
    };

    python-lint =
      pkgs.runCommand "python-lint" {
        nativeBuildInputs = [pkgs.ruff];
      } ''
        ruff check --no-cache --select E,F,W --ignore E501 \
          ${self}/pkgs/nixos-hotspot ${self}/checks/hotspot
        touch $out
      '';

    shell-lint =
      pkgs.runCommand "shell-lint" {
        nativeBuildInputs = [pkgs.shellcheck];
      } ''
        shellcheck -S warning \
          ${self}/scripts/setup-hibernation.sh \
          ${self}/scripts/lib/host-tools.sh
        touch $out
      '';

    quickshell-js-tests =
      pkgs.runCommand "quickshell-js-tests" {
        nativeBuildInputs = [pkgs.nodejs];
      } ''
        set -euo pipefail
        for t in ${self}/checks/js/test-*.js; do
          echo "Running $(basename "$t")..."
          node "$t"
        done
        touch $out
      '';
  }
  // (import ./quickshell.nix {
    inherit lib pkgs pkgsWithOverlay;
    wallpaper = vmCfg.nixos.theme.wallpaper;
  })
