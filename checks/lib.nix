{
  inputs,
  lib,
  desktopLib,
  self,
  system,
}: rec {
  vmCfg = self.nixosConfigurations.vm.config;
  physicalCfg = self.nixosConfigurations.firefly.config;

  mkHostOverride = extraModules:
    desktopLib.mkHost {
      inherit inputs self system extraModules;
      host = "vm";
    };

  mkSynthHost = extraModules:
    desktopLib.mkHost {
      inherit inputs self system;
      host = null;
      extraModules = [../hosts/vm/hardware.nix] ++ extraModules;
    };

  mkProfileHost = profilePath: extra:
    mkSynthHost (
      [
        profilePath
        {
          nixos = {
            host = "synth";
            user = "ratul";
          };
        }
      ]
      ++ extra
    );

  fprintSddmCfg =
    (mkHostOverride [
      {
        services.fprintd.enable = true;
      }
    ]).config;

  sddmOverrideCfg =
    (mkHostOverride [
      {
        nixos.theme.sddmWallpaper = lib.mkForce ../wallpaper/granite_waves.png;
      }
    ]).config;

  nvidiaCfg =
    (mkSynthHost [
      ../profiles/nvidia
      {
        nixos = {
          host = "synth-nvidia";
          user = "ratul";
        };
      }
    ]).config;

  hybridCfg =
    (mkSynthHost [
      ../profiles/nvidia-laptop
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
    ]).config;

  failedMessages = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);

  evalClean = name: cfg: let
    failed = failedMessages cfg;
    drv = builtins.unsafeDiscardStringContext cfg.system.build.toplevel.drvPath;
  in
    assert lib.assertMsg (failed == []) "${name} failed assertions: ${lib.concatStringsSep "; " failed}"; drv;

  assertFailsCleanly = name: cfg:
    assert lib.assertMsg (failedMessages cfg != []) "${name}: expected non-empty failed assertions";
    assert lib.assertMsg (!(builtins.tryEval cfg.system.build.toplevel.drvPath).success) "${name}: expected toplevel.drvPath evaluation to fail assertions"; true;

  pkgNamesOf = pkgsList: map (p: p.pname or p.name or "") pkgsList;
  hasPkgPrefixIn = prefix: names: lib.any (n: lib.hasPrefix prefix n) names;
  hasPkgExactOrPrefix = prefix: names: lib.any (n: n == prefix || lib.hasPrefix "${prefix}-" n) names;
}
