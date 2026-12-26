{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) vmCfg fprintSddmCfg mkSynthHost failedMessages pkgNamesOf hasPkgExactOrPrefix;

  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
  fpCfg =
    (mkSynthHost [
      {
        nixos = {
          host = "zbook";
          user = "ratul";
          hardware.profile = "intel";
          security = {
            fingerprint.enable = true;
            fprintTui.enable = true;
          };
        };
      }
    ]).config;

  fpFailed = failedMessages fpCfg;
  fpDrv = builtins.unsafeDiscardStringContext fpCfg.system.build.toplevel.drvPath;
  fpSysPkgNames = pkgNamesOf fpCfg.environment.systemPackages;
  hasFpSysPkg = prefix: hasPkgExactOrPrefix prefix fpSysPkgNames;
  hmFp = fpCfg.home-manager.users.${fpCfg.nixos.user};
  hypridleConf = hmFp.xdg.configFile."hypr/hypridle.conf".text;
  lockBeforeSleepExec = hmUser.systemd.user.services.lock-before-sleep.Service.ExecStart;
  listeners = hmFp.services.hypridle.settings.listener;
  hasTimeout = t: builtins.any (l: (l.timeout or 0) == t) listeners;
in {
  eval-idle-security =
    assert lib.assertMsg (fpFailed == []) "eval-idle-security failed assertions: ${lib.concatStringsSep "; " fpFailed}";
    assert lib.assertMsg fpCfg.nixos.security.fingerprint.enable "physical fpCfg must enable nixos.security.fingerprint";
    assert lib.assertMsg fpCfg.services.fprintd.enable "physical fpCfg must enable services.fprintd";
    assert lib.assertMsg (hasFpSysPkg "fprint-tui") "physical fpCfg must install fprint-tui";
    assert lib.assertMsg fpCfg.nixos.idle.enable "physical host must default nixos.idle.enable = true";
    assert lib.assertMsg (fpCfg.nixos.idle.dimTimeout == 150) "default dimTimeout must be 150";
    assert lib.assertMsg (fpCfg.nixos.idle.lockTimeout == 300) "default lockTimeout must be 300";
    assert lib.assertMsg (fpCfg.nixos.idle.dpmsTimeout == 330) "default dpmsTimeout must be 330";
    assert lib.assertMsg (fpCfg.nixos.idle.suspendTimeout == 900) "default suspendTimeout must be 900";
    assert lib.assertMsg (fpCfg.security.pam.services ? nixos-lock-password) "nixos-lock-password must be declared on physical host";
    assert lib.assertMsg (!fpCfg.security.pam.services.nixos-lock-password.fprintAuth) "nixos-lock-password must disable fprintAuth";
    assert lib.assertMsg (fpCfg.security.pam.services ? nixos-lock-fingerprint) "nixos-lock-fingerprint must be declared when fingerprint.enable = true";
    assert lib.assertMsg (!fpCfg.security.pam.services.nixos-lock-fingerprint.unixAuth) "nixos-lock-fingerprint must disable unixAuth";
    assert lib.assertMsg fpCfg.security.pam.services.nixos-lock-fingerprint.fprintAuth "nixos-lock-fingerprint must enable fprintAuth";
    assert lib.assertMsg (!fpCfg.security.pam.services.sddm.fprintAuth) "sddm PAM must remain password-only when fingerprint.enable = true";
    assert lib.assertMsg (!fpCfg.security.pam.services.sddm-greeter.fprintAuth) "sddm-greeter PAM must remain password-only when fingerprint.enable = true";
    assert lib.assertMsg (!fpCfg.security.pam.services.login.fprintAuth) "login PAM must remain password-only when fingerprint.enable = true";
    assert lib.assertMsg (!fprintSddmCfg.security.pam.services.login.fprintAuth) "login PAM must remain password-only even if services.fprintd.enable is forced";
    assert lib.assertMsg fpCfg.security.pam.services.sudo.fprintAuth "sudo PAM must enable fprintAuth when fingerprint.enable = true";
    assert lib.assertMsg fpCfg.security.pam.services."polkit-1".fprintAuth "polkit-1 PAM must enable fprintAuth when fingerprint.enable = true";
    assert lib.assertMsg hmFp.services.hypridle.enable "hypridle must be active on physical host";
    assert lib.assertMsg (!hmFp.services.hypridle.settings.general.ignore_dbus_inhibit) "hypridle ignore_dbus_inhibit must be false";
    assert lib.assertMsg ((hmFp.services.hypridle.settings.general.before_sleep_cmd or "X") == "") "hypridle before_sleep_cmd must be empty";
    assert lib.assertMsg (hasTimeout 150 && hasTimeout 300 && hasTimeout 330 && hasTimeout 900) "hypridle listeners must configure 150/300/330/900s timeouts";
    assert lib.assertMsg (hmFp.systemd.user.services ? lock-before-sleep) "lock-before-sleep must be present on physical host";
      pkgs.runCommand "eval-idle-security" {
        nativeBuildInputs = [pkgs.gnugrep];
      } ''
        set -euo pipefail
        printf '%s\n' ${lib.escapeShellArg fpDrv} > $out
        hypridle_conf=${pkgs.writeText "hypridle.conf" hypridleConf}
        grep -q 'qylock-lock' "$hypridle_conf"
        grep -q "hl.dispatch(hl.dsp.dpms('on'))" "$hypridle_conf"
        grep -q "hl.dispatch(hl.dsp.dpms('off'))" "$hypridle_conf"
        dim_bin="$(grep -oE '/nix/store/[^ ]+-nixos-idle-dim/bin/nixos-idle-dim' "$hypridle_conf" | head -n1)"
        test -x "$dim_bin"
        grep -q '/sys/class/backlight' "$dim_bin"
        grep -q 'systemctl suspend' "$hypridle_conf"

        lbs_bin=${lib.escapeShellArg lockBeforeSleepExec}
        test -x "$lbs_bin"
        grep -q 'systemd-inhibit' "$lbs_bin"
        grep -q 'mode=delay' "$lbs_bin"
        watch_dir="$(tr ":='" "\n" < "$lbs_bin" | grep -E '^/nix/store/[^/]+-nixos-lock-before-sleep-watch/bin$' | head -n1)"
        watch_bin="$watch_dir/nixos-lock-before-sleep-watch"
        test -x "$watch_bin"
        grep -q 'PrepareForSleep' "$watch_bin"
        grep -q 'qylock-lock' "$watch_bin"
      '';
}
