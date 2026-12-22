{
  lib,
  pkgs,
  vmCfg,
  physicalCfg,
  qylockOverrideCfg,
}: let
  vmSessionPaths = map (p: "${p}") vmCfg.services.displayManager.sessionPackages;
  physicalSessionPaths = map (p: "${p}") physicalCfg.services.displayManager.sessionPackages;
  vmQylock = vmCfg.programs.qylock;
  physicalQylock = physicalCfg.programs.qylock;
  overrideQylock = qylockOverrideCfg.programs.qylock;
in
  assert lib.assertMsg vmQylock.enable "vm must enable programs.qylock";
  assert lib.assertMsg vmQylock.sddm.enable "vm must enable programs.qylock.sddm";
  assert lib.assertMsg (!vmQylock.quickshell.enable) "vm must disable upstream programs.qylock.quickshell (using split-PAM patched wrapper)";
  assert lib.assertMsg (vmQylock.theme == "material-you-dark") "vm qylock theme must default to material-you-dark";
  assert lib.assertMsg physicalQylock.enable "physical host must enable programs.qylock";
  assert lib.assertMsg (physicalQylock.theme == "material-you-dark") "physical host qylock theme must default to material-you-dark";
  assert lib.assertMsg (overrideQylock.theme == "clockwork/tape") "override qylock theme mismatch";
    pkgs.runCommand "login-check" {} ''
      set -euo pipefail

      check_sessions() {
        local label="$1"
        shift
        local found_hyprland=0
        for pkg in "$@"; do
          if [ -f "$pkg/share/wayland-sessions/hyprland.desktop" ]; then
            found_hyprland=1
          fi
          if [ -e "$pkg/share/wayland-sessions/hyprland-uwsm.desktop" ]; then
            echo "FAIL ($label): hyprland-uwsm.desktop must not exist in $pkg" >&2
            exit 1
          fi
        done
        if [ "$found_hyprland" -ne 1 ]; then
          echo "FAIL ($label): hyprland.desktop missing from sessionPackages" >&2
          exit 1
        fi
      }

      check_sessions "vm" ${lib.concatMapStringsSep " " lib.escapeShellArg vmSessionPaths}
      check_sessions "physical" ${lib.concatMapStringsSep " " lib.escapeShellArg physicalSessionPaths}

      touch $out
    ''
