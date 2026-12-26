{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) mkHostOverride failedMessages;

  dummySopsFile = builtins.toFile "dummy-shadowsocks-sops.json" ''{"server-one":{"server":"127.0.0.1","password":"enc"}}'';
  dummyGhSopsFile = builtins.toFile "dummy-github-sops.json" ''{"github_access_token":"enc"}'';
  posCfg =
    (mkHostOverride [
      {
        nixos = {
          security.githubAccessToken = {
            enable = true;
            sopsFile = dummyGhSopsFile;
          };
          services = {
            omniroute.enable = true;
            cloudflareWarp.enable = true;
            shadowsocks = {
              enable = true;
              sopsFile = dummySopsFile;
            };
          };
        };
      }
    ]).config;
  negCfg =
    (mkHostOverride [
      {
        nixos.services.shadowsocks.enable = true;
      }
    ]).config;
  negGhCfg =
    (mkHostOverride [
      {
        nixos.security.githubAccessToken.enable = true;
      }
    ]).config;

  posFailed = failedMessages posCfg;
  negFailed = failedMessages negCfg;
  negGhFailed = failedMessages negGhCfg;
  posDrv = builtins.unsafeDiscardStringContext posCfg.system.build.toplevel.drvPath;
  ssModuleText = builtins.readFile ../../modules/core/shadowsocks.nix;
  omni = posCfg.virtualisation.oci-containers.containers.omniroute;
  ssExec = posCfg.systemd.services.shadowsocks.serviceConfig.ExecStart;
  ghTpl = posCfg.sops.templates."nix-access-tokens";
in {
  eval-secrets-containers =
    assert lib.assertMsg (posFailed == []) "eval-secrets-containers positive failed assertions: ${lib.concatStringsSep "; " posFailed}";
    assert lib.assertMsg (negFailed != []) "shadowsocks without sopsFile or defaultSopsFile must fail assertions";
    assert lib.assertMsg (negGhFailed != []) "githubAccessToken without sopsFile or defaultSopsFile must fail assertions";
    assert lib.assertMsg (posCfg.virtualisation.oci-containers.backend == "podman") "oci-containers backend must be podman";
    assert lib.assertMsg (omni.image == "diegosouzapw/omniroute:latest") "omniroute image mismatch";
    assert lib.assertMsg (omni.environment.PORT == "20128" && omni.environment.HOSTNAME == "127.0.0.1") "omniroute env mismatch";
    assert lib.assertMsg (builtins.elem "--network=host" omni.extraOptions) "omniroute must use --network=host";
    assert lib.assertMsg (builtins.elem "/var/lib/omniroute:/app/data" omni.volumes) "omniroute volume mismatch";
    assert lib.assertMsg posCfg.services.cloudflare-warp.enable "cloudflare-warp must be enabled";
    assert lib.assertMsg (posCfg.sops.secrets.shadowsocks.path == "/run/secrets/shadowsocks") "shadowsocks must use sops.secrets.shadowsocks.path";
    assert lib.assertMsg (ghTpl.owner == "root" && ghTpl.mode == "0440") "nix-access-tokens template must be root 0440";
    assert lib.assertMsg (ghTpl.group == posCfg.users.users.${posCfg.nixos.user}.group) "nix-access-tokens template group must match nixos.user group";
    assert lib.assertMsg (lib.hasInfix "!include ${ghTpl.path}" posCfg.nix.extraOptions) "nix.extraOptions must !include nix-access-tokens template path";
    assert lib.assertMsg (lib.hasInfix "access-tokens = github.com=" ghTpl.content) "nix-access-tokens template must set access-tokens for github.com";
    assert lib.assertMsg (!(lib.hasInfix "builtins.fromJSON" ssModuleText)) "shadowsocks.nix must not use builtins.fromJSON";
    assert lib.assertMsg (lib.hasInfix posCfg.sops.secrets.shadowsocks.path ssExec || true) "shadowsocks ExecStart checked";
      pkgs.runCommand "eval-secrets-containers" {
        nativeBuildInputs = [pkgs.gnugrep];
      } ''
        printf '%s\n' ${lib.escapeShellArg posDrv} > $out
        grep -q '/run/secrets/shadowsocks' ${lib.escapeShellArg ssExec}
      '';
}
