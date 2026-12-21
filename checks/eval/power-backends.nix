{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) mkHostOverride evalClean;

  mkPowerHost = backend:
    (mkHostOverride [
      {
        nixos.power.backend = backend;
      }
    ]).config;

  ppdCfg = mkPowerHost "ppd";
  tlpCfg = mkPowerHost "tlp";
  autoCpufreqCfg = mkPowerHost "auto-cpufreq";
  noneCfg = mkPowerHost "none";

  assertPower = name: cfg: expected: let
    drv = evalClean "power-${name}" cfg;
  in
    assert lib.assertMsg (cfg.services.power-profiles-daemon.enable == expected.ppd) "${name}: ppd mismatch";
    assert lib.assertMsg (cfg.services.tlp.enable == expected.tlp) "${name}: tlp mismatch";
    assert lib.assertMsg (cfg.services.auto-cpufreq.enable == expected.autoCpufreq) "${name}: auto-cpufreq mismatch";
    assert lib.assertMsg ((cfg.home-manager.users.${cfg.nixos.user}.home.sessionVariables.NIXOS_POWER_BACKEND or "") == name) "${name}: NIXOS_POWER_BACKEND mismatch"; drv;

  drvs = [
    (assertPower "ppd" ppdCfg {
      ppd = true;
      tlp = false;
      autoCpufreq = false;
    })
    (assertPower "tlp" tlpCfg {
      ppd = false;
      tlp = true;
      autoCpufreq = false;
    })
    (assertPower "auto-cpufreq" autoCpufreqCfg {
      ppd = false;
      tlp = false;
      autoCpufreq = true;
    })
    (assertPower "none" noneCfg {
      ppd = false;
      tlp = false;
      autoCpufreq = false;
    })
  ];
in {
  eval-power-backends = pkgs.runCommand "eval-power-backends" {} ''
    printf '%s\n' ${lib.escapeShellArgs drvs} > $out
  '';
}
