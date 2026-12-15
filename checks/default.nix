{
  inputs,
  lib,
  pkgs,
  pkgsWithOverlay,
  riceLib,
  self,
  system,
}: let
  vmCfg = self.nixosConfigurations.vm.config;
  physicalCfg = self.nixosConfigurations.firefly.config;

  sddmOverrideCfg =
    (riceLib.mkHost {
      inherit inputs self system;
      host = "vm";
      extraModules = [
        {
          nixos.theme.sddmWallpaper = lib.mkForce ../assets/wallpapers/moon.png;
        }
      ];
    }).config;

  evalChecks = import ./eval.nix {
    inherit inputs lib pkgs riceLib self system vmCfg physicalCfg;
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
      inherit lib pkgs pkgsWithOverlay vmCfg physicalCfg;
      nvidiaCfg =
        (riceLib.mkHost {
          inherit inputs self system;
          host = null;
          extraModules = [
            ../hosts/vm/hardware.nix
            ../profiles/nvidia.nix
            {
              nixos = {
                host = "synth-nvidia";
                user = "ratul";
              };
            }
          ];
        }).config;
      hybridCfg =
        (riceLib.mkHost {
          inherit inputs self system;
          host = null;
          extraModules = [
            ../hosts/vm/hardware.nix
            ../profiles/nvidia-laptop.nix
            {
              nixos = {
                host = "synth-hybrid";
                user = "ratul";
                hardware.nvidia.prime = {
                  intelBusId = "PCI:0:2:0";
                  nvidiaBusId = "PCI:1:0:0";
                };
              };
            }
          ];
        }).config;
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
