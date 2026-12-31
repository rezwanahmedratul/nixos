{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) vmCfg mkHostOverride failedMessages pkgNamesOf hasPkgPrefixIn;

  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
  dummySopsFile = builtins.toFile "dummy-optin-sops.json" ''{"server-one":{"server":"127.0.0.1","password":"enc"}}'';
  optSys = mkHostOverride [
    {
      nixos.services = {
        cloudflareWarp.enable = true;
        docker.enable = true;
        kdeconnect.enable = true;
        modemManager.enable = true;
        crashWatch.enable = true;
        gvfs.enable = true;
        udisks2.enable = true;
        shadowsocks = {
          enable = true;
          sopsFile = dummySopsFile;
        };
        nfs.enable = true;
        printing.enable = true;
        syncthing.enable = true;
        thunar.enable = true;
        flatpak.enable = true;
        steam.enable = true;
      };
      nixos.apps = {
        libreoffice.enable = true;
        telegram.enable = true;
        localsend.enable = true;
        obsStudio.enable = true;
        abDownloadManager.enable = true;
        altersend.enable = true;
        t3code.enable = true;
        vscode.enable = true;
        antigravity.enable = true;
        ai = {
          claudeCode.enable = true;
          openCode.enable = true;
          geminiCli.enable = true;
        };
      };
    }
  ];
  optCfg = optSys.config;
  failed = failedMessages optCfg;
  optDrv = builtins.unsafeDiscardStringContext optCfg.system.build.toplevel.drvPath;
  hmOptUser = optCfg.home-manager.users.${optCfg.nixos.user};
  sysPkgNames = pkgNamesOf optCfg.environment.systemPackages;
  hmPkgNames = pkgNamesOf hmOptUser.home.packages;
  optAllPkgNames = sysPkgNames ++ hmPkgNames;
  vmAllPkgNames = (pkgNamesOf vmCfg.environment.systemPackages) ++ (pkgNamesOf hmUser.home.packages);
  excludedPrefixes = [
    "tailscale"
    "vscodium"
    "zed-editor"
    "evil-helix"
    "doom-emacs"
    "jetbrains"
    "herdr"
  ];
  steamBuildCmd = optCfg.programs.steam.package.buildCommand or "";
  unpatchedSteamUnwrappedOut = builtins.unsafeDiscardStringContext optSys.pkgs.steam-unwrapped.outPath;
  vscodeSettingsJson = builtins.toJSON (hmOptUser.programs.vscode.profiles.default.userSettings or {});
in {
  eval-opt-ins =
    assert lib.assertMsg (failed == []) "eval-opt-ins failed assertions: ${lib.concatStringsSep "; " failed}";
    assert lib.assertMsg optCfg.services.nfs.server.enable "nfs.server must be enabled";
    assert lib.assertMsg optCfg.services.rpcbind.enable "rpcbind must be enabled";
    assert lib.assertMsg optCfg.services.printing.enable "printing must be enabled";
    assert lib.assertMsg optCfg.services.avahi.enable "avahi must be enabled";
    assert lib.assertMsg optCfg.services.ipp-usb.enable "ipp-usb must be enabled";
    assert lib.assertMsg optCfg.services.udisks2.enable "udisks2 must be enabled when opted in";
    assert lib.assertMsg optCfg.services.gvfs.enable "gvfs must be enabled when opted in";
    assert lib.assertMsg optCfg.networking.modemmanager.enable "modemmanager must be enabled when opted in";
    assert lib.assertMsg optCfg.programs.kdeconnect.enable "kdeconnect must be enabled when opted in";
    assert lib.assertMsg (hasPkgPrefixIn "kdeconnect" hmPkgNames) "kdeconnect-kde must be installed when opted in";
    assert lib.assertMsg (builtins.elem "docker" optCfg.users.users.${optCfg.nixos.user}.extraGroups) "nixos.user must belong to docker group when opted in";
    assert lib.assertMsg (hasPkgPrefixIn "docker-compose" sysPkgNames) "docker-compose must be installed when opted in";
    assert lib.assertMsg optCfg.services.syncthing.enable "syncthing must be enabled";
    assert lib.assertMsg optCfg.programs.thunar.enable "thunar must be enabled";
    assert lib.assertMsg optCfg.services.flatpak.enable "flatpak must be enabled";
    assert lib.assertMsg optCfg.programs.localsend.enable "localsend must be enabled";
    assert lib.assertMsg (hasPkgPrefixIn "nixos-localsend-share" hmPkgNames) "nixos-localsend-share must be installed when localsend.enable = true";
    assert lib.assertMsg (hmOptUser.xdg.desktopEntries ? nixos-localsend-share) "nixos-localsend-share desktop entry must exist when localsend.enable = true";
    assert lib.assertMsg (!(hasPkgPrefixIn "nixos-localsend-share" (pkgNamesOf hmUser.home.packages))) "nixos-localsend-share must NOT be installed when localsend.enable = false";
    assert lib.assertMsg (!(hmUser.xdg.desktopEntries ? nixos-localsend-share)) "nixos-localsend-share desktop entry must NOT exist when localsend.enable = false";
    assert lib.assertMsg (hmOptUser.systemd.user.services ? nixos-crash-watch) "nixos-crash-watch user service must be configured";
    assert lib.assertMsg optCfg.programs.steam.enable "steam must be enabled";
    assert lib.assertMsg optCfg.programs.gamescope.enable "gamescope must be enabled";
    assert lib.assertMsg optCfg.programs.gamemode.enable "gamemode must be enabled";
    assert lib.assertMsg (hasPkgPrefixIn "mangohud" sysPkgNames) "mangohud must be installed with steam";
    assert lib.assertMsg (lib.hasInfix "steam-unwrapped" steamBuildCmd && !(lib.hasInfix unpatchedSteamUnwrappedOut steamBuildCmd)) "steam must link patched steam-unwrapped with GPU desktop flags stripped";
    assert lib.assertMsg hmOptUser.programs.vscode.enable "vscode must be enabled in HM";
    assert lib.assertMsg (!(lib.hasInfix "matugen" vscodeSettingsJson) && !(lib.hasInfix "nixos" vscodeSettingsJson)) "vscode must keep its own theme";
    assert lib.assertMsg (hasPkgPrefixIn "libreoffice" optAllPkgNames) "libreoffice must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "telegram-desktop" optAllPkgNames) "telegram-desktop must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "obs-studio" optAllPkgNames) "obs-studio must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "ab-download-manager" optAllPkgNames) "ab-download-manager must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "altersend" optAllPkgNames) "altersend must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "t3code" optAllPkgNames) "t3code must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "google-antigravity" optAllPkgNames) "google-antigravity must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "claude-code" optAllPkgNames) "llm-agents claude-code must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "opencode" optAllPkgNames) "llm-agents opencode must be installed";
    assert lib.assertMsg (hasPkgPrefixIn "gemini-cli" optAllPkgNames) "llm-agents gemini-cli must be installed";
    assert lib.assertMsg (optCfg.virtualisation.docker.enable && !optCfg.virtualisation.podman.enable && !optCfg.services.tailscale.enable) "docker must be enabled and podman and tailscale must stay disabled";
    assert lib.assertMsg (lib.all (p: !(hasPkgPrefixIn p optAllPkgNames)) excludedPrefixes) "excluded packages must remain absent in opt-in config";
    assert lib.assertMsg (lib.all (p: !(hasPkgPrefixIn p vmAllPkgNames)) excludedPrefixes) "excluded packages must remain absent in vm config";
      pkgs.runCommand "eval-opt-ins" {
        nativeBuildInputs = [pkgs.gnugrep];
      } ''
        printf '%s\n' ${lib.escapeShellArg optDrv} > $out
        grep -q 'PrefersNonDefaultGPU' ${../../modules/core/steam.nix}
        grep -q 'X-KDE-RunOnDiscreteGpu' ${../../modules/core/steam.nix}
      '';
}
