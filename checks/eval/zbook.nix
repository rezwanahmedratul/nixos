{
  lib,
  pkgs,
  self,
  checkLib,
}: let
  inherit (checkLib) physicalCfg failedMessages pkgNamesOf hasPkgExactOrPrefix;

  zbookCfg = physicalCfg;
  zbookFailed = failedMessages zbookCfg;
  zbookDrv = builtins.unsafeDiscardStringContext zbookCfg.system.build.toplevel.drvPath;
  hmZbook = zbookCfg.home-manager.users.${zbookCfg.nixos.user};
  gfxPkgNames = pkgNamesOf zbookCfg.hardware.graphics.extraPackages;
  hasGfxPkg = prefix: hasPkgExactOrPrefix prefix gfxPkgNames;
  zbookHmPkgNames = pkgNamesOf hmZbook.home.packages;
  hasZbookHmPkg = prefix: hasPkgExactOrPrefix prefix zbookHmPkgNames;
  zbookSysPkgNames = pkgNamesOf zbookCfg.environment.systemPackages;
  hasZbookSysPkg = prefix: hasPkgExactOrPrefix prefix zbookSysPkgNames;
  idleListeners = hmZbook.services.hypridle.settings.listener;
  hasIdleTimeout = t: builtins.any (l: (l.timeout or 0) == t) idleListeners;
in {
  eval-zbook =
    assert lib.assertMsg (!(self.nixosConfigurations ? default)) "hosts/default template must be excluded from flake nixosConfigurations";
    assert lib.assertMsg (self.nixosConfigurations ? zbook && self.nixosConfigurations ? vm) "flake nixosConfigurations must auto-discover zbook and vm";
    assert lib.assertMsg (zbookFailed == []) "zbook failed assertions: ${lib.concatStringsSep "; " zbookFailed}";
    assert lib.assertMsg (zbookCfg.nixos.host == "zbook") "zbook host mismatch";
    assert lib.assertMsg (zbookCfg.nixos.user == "ratul") "zbook user mismatch";
    assert lib.assertMsg (zbookCfg.nixos.hardware.profile == "intel") "zbook profile must be intel";
    assert lib.assertMsg zbookCfg.nixos.hardware.intel.enable "zbook must enable intel hardware";
    assert lib.assertMsg zbookCfg.hardware.cpu.intel.updateMicrocode "zbook must enable Intel microcode";
    assert lib.assertMsg (builtins.elem "kvm-intel" zbookCfg.boot.kernelModules) "zbook must include kvm-intel";
    assert lib.assertMsg (zbookCfg.fileSystems."/".fsType == "btrfs") "zbook / must be btrfs";
    assert lib.assertMsg (builtins.elem "subvol=home" zbookCfg.fileSystems."/home".options) "zbook /home must mount subvol=home";
    assert lib.assertMsg (builtins.elem "subvol=nix" zbookCfg.fileSystems."/nix".options) "zbook /nix must mount subvol=nix";
    assert lib.assertMsg (zbookCfg.swapDevices != []) "zbook must configure swapDevices";
    assert lib.assertMsg zbookCfg.nixos.swap.hibernation.enable "zbook must enable hibernation";
    assert lib.assertMsg (hasGfxPkg "intel-media-driver") "intel profile must install intel-media-driver";
    assert lib.assertMsg (hasGfxPkg "vpl-gpu-rt") "intel profile must install vpl-gpu-rt";
    assert lib.assertMsg (hasGfxPkg "intel-vaapi-driver") "intel profile must install intel-vaapi-driver";
    assert lib.assertMsg (!(hasGfxPkg "libva-vdpau-driver")) "intel profile must omit legacy libva-vdpau-driver";
    assert lib.assertMsg (!(hasGfxPkg "libvdpau-va-gl")) "intel profile must omit legacy libvdpau-va-gl";
    assert lib.assertMsg ((zbookCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "iHD") "intel profile must set LIBVA_DRIVER_NAME=iHD";
    assert lib.assertMsg (zbookCfg.nixos.power.backend == "tlp" && zbookCfg.services.tlp.enable) "zbook must enable tlp";
    assert lib.assertMsg (!zbookCfg.services.auto-cpufreq.enable && !zbookCfg.services.power-profiles-daemon.enable) "zbook must disable auto-cpufreq and ppd when using tlp";
    assert lib.assertMsg ((zbookCfg.nix.settings.max-jobs or null) == 2 && (zbookCfg.nix.settings.cores or null) == 8) "zbook must cap nix max-jobs=2 and cores=8";
    assert lib.assertMsg (!zbookCfg.virtualisation.docker.enable && !zbookCfg.networking.modemmanager.enable && !zbookCfg.services.smartd.enable && !zbookCfg.nixos.services.crashWatch.enable) "zbook must disable opt-in daemons set false in variables.nix";
    assert lib.assertMsg (zbookCfg.programs.kdeconnect.enable && zbookCfg.services.avahi.enable && zbookCfg.services.gvfs.enable && zbookCfg.services.udisks2.enable) "zbook must enable opt-in daemons set true in variables.nix (including udisks2 pulled in by gvfs)";
    assert lib.assertMsg (zbookCfg.services.cloudflare-warp.enable && zbookCfg.nixos.network.hotspot.enable) "zbook must keep cloudflare-warp and hotspot enabled";
    assert lib.assertMsg hmZbook.programs.alacritty.enable "zbook must enable alacritty";
    assert lib.assertMsg zbookCfg.services.fprintd.enable "zbook must enable fprintd";
    assert lib.assertMsg (hasZbookSysPkg "fprint-tui") "zbook must install fprint-tui";
    assert lib.assertMsg zbookCfg.nixos.toolchains.enable "zbook must enable nixos.toolchains";
    assert lib.assertMsg zbookCfg.nixos.apps.vscode.enable "zbook must enable nixos.apps.vscode";
    assert lib.assertMsg zbookCfg.nixos.apps.localsend.enable "zbook must enable nixos.apps.localsend";
    assert lib.assertMsg zbookCfg.services.flatpak.enable "zbook must enable flatpak via applications.nix";
    assert lib.assertMsg (hasZbookHmPkg "android-tools") "zbook must install android-tools";
    assert lib.assertMsg (hasZbookHmPkg "freerdp") "zbook must install freerdp";
    assert lib.assertMsg (hasZbookHmPkg "google-antigravity") "zbook must install google-antigravity-ide";
    assert lib.assertMsg (hasZbookHmPkg "krdc") "zbook must install krdc";
    assert lib.assertMsg (hasZbookHmPkg "okular") "zbook must install okular";
    assert lib.assertMsg (hasZbookHmPkg "libreoffice") "zbook must install libreoffice";
    assert lib.assertMsg (hasZbookHmPkg "pangolin-cli") "zbook must install pangolin-cli";
    assert lib.assertMsg (hasZbookHmPkg "telegram-desktop") "zbook must install telegram-desktop";
    assert lib.assertMsg (hasZbookHmPkg "ab-download-manager") "zbook must install ab-download-manager";
    assert lib.assertMsg (hasZbookHmPkg "altersend") "zbook must install altersend";
    assert lib.assertMsg (hasZbookHmPkg "t3code") "zbook must install t3code";
    assert lib.assertMsg (!(builtins.elem "com.abdownloadmanager.abdownloadmanager" zbookCfg.services.flatpak.packages)) "zbook must not install ab-download-manager via flatpak";
    assert lib.assertMsg (!(hasZbookHmPkg "gemini-cli")) "zbook must not install gemini-cli";
    assert lib.assertMsg (zbookCfg.nixos.login.enable && zbookCfg.nixos.login.theme == "sword") "zbook qylock settings mismatch";
    assert lib.assertMsg (zbookCfg.nixos.hyprland.monitors == ["eDP-1, 1920x1200@60, 0x0, 1.20"]) "zbook monitor mismatch";
    assert lib.assertMsg (!zbookCfg.nixos.hyprland.blur.enable && !zbookCfg.nixos.hyprland.shadow.enable && zbookCfg.nixos.hyprland.animations.enable && zbookCfg.nixos.hyprland.touchpad.enable) "zbook Hyprland effects and touchpad mismatch";
    assert lib.assertMsg (hmZbook.services.hypridle.enable && hasIdleTimeout 150 && hasIdleTimeout 300 && hasIdleTimeout 330 && hasIdleTimeout 900) "zbook hypridle timers mismatch";
      pkgs.runCommand "eval-zbook" {} ''
        printf '%s\n' ${lib.escapeShellArg zbookDrv} > $out
      '';
}
