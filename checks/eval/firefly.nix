{
  lib,
  pkgs,
  self,
  checkLib,
}: let
  inherit (checkLib) physicalCfg failedMessages pkgNamesOf hasPkgExactOrPrefix;

  fireflyCfg = physicalCfg;
  fireflyFailed = failedMessages fireflyCfg;
  fireflyDrv = builtins.unsafeDiscardStringContext fireflyCfg.system.build.toplevel.drvPath;
  hmFirefly = fireflyCfg.home-manager.users.${fireflyCfg.nixos.user};
  gfxPkgNames = pkgNamesOf fireflyCfg.hardware.graphics.extraPackages;
  hasGfxPkg = prefix: hasPkgExactOrPrefix prefix gfxPkgNames;
  fireflyHmPkgNames = pkgNamesOf hmFirefly.home.packages;
  hasFireflyHmPkg = prefix: hasPkgExactOrPrefix prefix fireflyHmPkgNames;
  fireflySysPkgNames = pkgNamesOf fireflyCfg.environment.systemPackages;
  hasFireflySysPkg = prefix: hasPkgExactOrPrefix prefix fireflySysPkgNames;
  idleListeners = hmFirefly.services.hypridle.settings.listener;
  hasIdleTimeout = t: builtins.any (l: (l.timeout or 0) == t) idleListeners;
in {
  eval-firefly = assert lib.assertMsg (!(self.nixosConfigurations ? default)) "hosts/default template must be excluded from flake nixosConfigurations";
  assert lib.assertMsg (self.nixosConfigurations ? firefly && self.nixosConfigurations ? vm) "flake nixosConfigurations must auto-discover firefly and vm";
  assert lib.assertMsg (fireflyFailed == []) "firefly failed assertions: ${lib.concatStringsSep "; " fireflyFailed}";
  assert lib.assertMsg (fireflyCfg.nixos.host == "firefly") "firefly host mismatch";
  assert lib.assertMsg (fireflyCfg.nixos.user == "ratul") "firefly user mismatch";
  assert lib.assertMsg (fireflyCfg.nixos.hardware.profile == "intel") "firefly profile must be intel";
  assert lib.assertMsg fireflyCfg.nixos.hardware.intel.enable "firefly must enable intel hardware";
  assert lib.assertMsg (fireflyCfg.networking.hostId == "5ab03f50") "firefly hostId must be 5ab03f50";
  assert lib.assertMsg fireflyCfg.hardware.cpu.intel.updateMicrocode "firefly must enable Intel microcode";
  assert lib.assertMsg (builtins.elem "kvm-intel" fireflyCfg.boot.kernelModules) "firefly must include kvm-intel";
  assert lib.assertMsg (fireflyCfg.fileSystems."/".fsType == "btrfs") "firefly / must be btrfs";
  assert lib.assertMsg (builtins.elem "subvol=home" fireflyCfg.fileSystems."/home".options) "firefly /home must mount subvol=home";
  assert lib.assertMsg (builtins.elem "subvol=nix" fireflyCfg.fileSystems."/nix".options) "firefly /nix must mount subvol=nix";
  assert lib.assertMsg (fireflyCfg.swapDevices != []) "firefly must configure swapDevices";
  assert lib.assertMsg (hasGfxPkg "intel-media-driver") "intel profile must install intel-media-driver";
  assert lib.assertMsg (hasGfxPkg "vpl-gpu-rt") "intel profile must install vpl-gpu-rt";
  assert lib.assertMsg (hasGfxPkg "intel-vaapi-driver") "intel profile must install intel-vaapi-driver";
  assert lib.assertMsg (!(hasGfxPkg "libva-vdpau-driver")) "intel profile must omit legacy libva-vdpau-driver";
  assert lib.assertMsg (!(hasGfxPkg "libvdpau-va-gl")) "intel profile must omit legacy libvdpau-va-gl";
  assert lib.assertMsg ((fireflyCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "iHD") "intel profile must set LIBVA_DRIVER_NAME=iHD";
  assert lib.assertMsg fireflyCfg.services.power-profiles-daemon.enable "firefly must enable ppd";
  assert lib.assertMsg hmFirefly.programs.alacritty.enable "firefly must enable alacritty";
  assert lib.assertMsg fireflyCfg.services.fprintd.enable "firefly must enable fprintd";
  assert lib.assertMsg (hasFireflySysPkg "fprint-tui") "firefly must install fprint-tui";
  assert lib.assertMsg fireflyCfg.nixos.apps.antigravity.enable "firefly must enable nixos.apps.antigravity";
  assert lib.assertMsg (hasFireflyHmPkg "google-antigravity") "firefly must install google-antigravity-ide";
  assert lib.assertMsg (!fireflyCfg.nixos.apps.ai.geminiCli.enable) "firefly must disable nixos.apps.ai.geminiCli";
  assert lib.assertMsg (!(hasFireflyHmPkg "gemini-cli")) "firefly must not install gemini-cli";
  assert lib.assertMsg (fireflyCfg.nixos.login.enable && fireflyCfg.nixos.login.theme == "material-you-dark") "firefly qylock settings mismatch";
  assert lib.assertMsg (fireflyCfg.nixos.hyprland.monitors == ["eDP-1, 1920x1200@60, 0x0, 1.20"]) "firefly monitor mismatch";
  assert lib.assertMsg (fireflyCfg.nixos.hyprland.blur.enable && fireflyCfg.nixos.hyprland.shadow.enable && fireflyCfg.nixos.hyprland.animations.enable && fireflyCfg.nixos.hyprland.touchpad.enable) "firefly Hyprland effects and touchpad must be enabled";
  assert lib.assertMsg (hmFirefly.services.hypridle.enable && hasIdleTimeout 150 && hasIdleTimeout 300 && hasIdleTimeout 330 && hasIdleTimeout 900) "firefly hypridle timers mismatch";
    pkgs.runCommand "eval-firefly" {} ''
      printf '%s\n' ${lib.escapeShellArg fireflyDrv} > $out
    '';
}
