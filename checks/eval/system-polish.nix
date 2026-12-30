{
  lib,
  pkgs,
  self,
  checkLib,
}: let
  inherit (checkLib) mkHostOverride mkProfileHost evalClean;

  vmCfg = self.nixosConfigurations.vm.config;
  nixosVmCfg = self.nixosConfigurations.nixos-vm.config;
  zbookCfg =
    if self.nixosConfigurations ? zbook
    then self.nixosConfigurations.zbook.config
    else null;

  ppdCfg =
    (mkHostOverride [
      {
        nixos.power.backend = "ppd";
      }
    ]).config;

  smartLidCfg =
    (mkHostOverride [
      {
        nixos.power.smartLid.enable = true;
      }
    ]).config;

  sshRlCfg =
    (mkHostOverride [
      {
        nixos.services.openssh.enable = true;
      }
    ]).config;

  sshNoRlCfg =
    (mkHostOverride [
      {
        nixos.services.openssh = {
          enable = true;
          rateLimit.enable = false;
        };
      }
    ]).config;

  sshNftCfg =
    (mkHostOverride [
      {
        networking.nftables.enable = true;
        nixos.services.openssh.enable = true;
      }
    ]).config;

  intelCfg = (mkProfileHost ../../profiles/intel []).config;
  amdCfg = (mkProfileHost ../../profiles/amd []).config;
  nvidiaCfg = (mkProfileHost ../../profiles/nvidia []).config;
  nvidiaLaptopCfg =
    (mkProfileHost ../../profiles/nvidia-laptop [
      {
        nixos.hardware.nvidia.prime = {
          intelBusId = "PCI:0:2:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      }
    ]).config;
  amdNvidiaHybridCfg =
    (mkProfileHost ../../profiles/amd-nvidia-hybrid [
      {
        nixos.hardware.nvidia.prime = {
          amdgpuBusId = "PCI:5:0:0";
          nvidiaBusId = "PCI:1:0:0";
        };
      }
    ]).config;

  swRenderAutoOffCfg =
    (mkHostOverride [
      {
        nixos.hardware.vm.softwareRender = lib.mkForce true;
        nixos.hyprland.autoSoftwareFallback = false;
      }
    ]).config;

  hasSleepHook = cfg: name: cfg.environment.etc ? "systemd/system-sleep/${name}";
  hasSysPkg = cfg: prefix: builtins.any (p: lib.hasPrefix prefix (p.pname or p.name or "")) cfg.environment.systemPackages;

  appSliceCfg = vmCfg.systemd.user.slices."app".sliceConfig or {};
  sessionSliceCfg = vmCfg.systemd.user.slices."session".sliceConfig or {};

  gvfsCfg =
    (mkHostOverride [
      {
        nixos.services.gvfs.enable = true;
      }
    ]).config;

  drvs =
    [
      (evalClean "polish-vm" vmCfg)
      (evalClean "polish-gvfs" gvfsCfg)
      (evalClean "polish-nixos-vm" nixosVmCfg)
      (evalClean "polish-ppd" ppdCfg)
      (evalClean "polish-smart-lid" smartLidCfg)
      (evalClean "polish-ssh-rl" sshRlCfg)
      (evalClean "polish-ssh-no-rl" sshNoRlCfg)
      (evalClean "polish-ssh-nft" sshNftCfg)
      (evalClean "polish-intel" intelCfg)
      (evalClean "polish-amd" amdCfg)
      (evalClean "polish-nvidia" nvidiaCfg)
      (evalClean "polish-nvidia-laptop" nvidiaLaptopCfg)
      (evalClean "polish-amd-nvidia-hybrid" amdNvidiaHybridCfg)
      (evalClean "polish-sw-fallback-off" swRenderAutoOffCfg)
    ]
    ++ lib.optional (zbookCfg != null) (evalClean "polish-zbook" zbookCfg);
in {
  eval-system-polish =
    # 1. systemd-oomd targets ONLY user app.slice (never session.slice, user.slice, or user@.service)
    assert lib.assertMsg vmCfg.systemd.oomd.enable "systemd.oomd must be enabled";
    assert lib.assertMsg (!vmCfg.systemd.oomd.enableRootSlice) "oomd enableRootSlice must be false";
    assert lib.assertMsg (!vmCfg.systemd.oomd.enableSystemSlice) "oomd enableSystemSlice must be false";
    assert lib.assertMsg (!vmCfg.systemd.oomd.enableUserSlices) "oomd enableUserSlices must be false";
    assert lib.assertMsg ((appSliceCfg.ManagedOOMMemoryPressure or "") == "kill") "user app.slice must set ManagedOOMMemoryPressure=kill";
    assert lib.assertMsg (!(appSliceCfg ? ManagedOOMSwap)) "user app.slice must not trigger oomd on swap";
    assert lib.assertMsg (!(sessionSliceCfg ? ManagedOOMMemoryPressure)) "user session.slice must never be marked for oomd";
    assert lib.assertMsg (!(vmCfg.systemd.user.units ? "slice")) "generic user slice unit must not be marked for oomd";
    # 2. gvfsd-fuse sleep hook (active only when gvfs is enabled)
    assert lib.assertMsg (!(hasSleepHook vmCfg "nixos-gvfs-unmount-fuse")) "nixos-gvfs-unmount-fuse sleep hook must be absent when gvfs is disabled";
    assert lib.assertMsg (hasSleepHook gvfsCfg "nixos-gvfs-unmount-fuse") "nixos-gvfs-unmount-fuse sleep hook must be installed when gvfs is enabled";
    # 3. S0ix sleep stats hook
    assert lib.assertMsg (hasSleepHook vmCfg "nixos-sleep-stats") "nixos-sleep-stats sleep hook must be installed";
    assert lib.assertMsg (lib.any (r: lib.hasInfix "/var/lib/nixos-sleep" r) vmCfg.systemd.tmpfiles.rules) "/var/lib/nixos-sleep tmpfiles rule must be configured";
    # 4. Smart AC/external-display lid policy (opt-in; preserves vm default & Lid Guard)
    assert lib.assertMsg (!vmCfg.nixos.power.smartLid.enable) "smartLid must default to false";
    assert lib.assertMsg (vmCfg.services.logind.settings.Login.HandleLidSwitchExternalPower == "suspend") "default HandleLidSwitchExternalPower must remain suspend";
    assert lib.assertMsg (smartLidCfg.services.logind.settings.Login.HandleLidSwitchExternalPower == "ignore") "smartLid must set HandleLidSwitchExternalPower=ignore";
    assert lib.assertMsg (smartLidCfg.services.logind.settings.Login.HandleLidSwitch == "suspend") "smartLid must keep HandleLidSwitch=suspend for battery";
    assert lib.assertMsg (hasSysPkg smartLidCfg "nixos-lid-policy") "smartLid must install nixos-lid-policy";
    assert lib.assertMsg (smartLidCfg.systemd.user.services ? nixos-smart-lid) "smartLid must declare nixos-smart-lid user service";
    # 5. Remembered per-power-state power profiles (active only when backend == ppd)
    assert lib.assertMsg (!(vmCfg.systemd.services ? nixos-powerprofiles-memory)) "nixos-powerprofiles-memory must be absent when backend=none";
    assert lib.assertMsg (ppdCfg.systemd.services ? nixos-powerprofiles-memory) "nixos-powerprofiles-memory must be enabled when backend=ppd";
    assert lib.assertMsg (zbookCfg == null || !(zbookCfg.systemd.services ? nixos-powerprofiles-memory)) "zbook (auto-cpufreq) must not run nixos-powerprofiles-memory";
    # 6. Software rendering auto-fallback option
    assert lib.assertMsg vmCfg.nixos.hyprland.autoSoftwareFallback "autoSoftwareFallback must default to true";
    assert lib.assertMsg (!swRenderAutoOffCfg.nixos.hyprland.autoSoftwareFallback) "autoSoftwareFallback must be overridable to false";
    # 7. Declarative rate-limited SSH (preserves opt-in)
    assert lib.assertMsg (nixosVmCfg.services.openssh.enable && !nixosVmCfg.services.openssh.openFirewall) "nixos-vm with rate-limited SSH must not leave unconditional openFirewall=true";
    assert lib.assertMsg (lib.hasInfix "--dport 22" sshRlCfg.networking.firewall.extraCommands && lib.hasInfix "recent" sshRlCfg.networking.firewall.extraCommands) "iptables SSH rate-limit rules must be present";
    assert lib.assertMsg (!sshRlCfg.services.openssh.openFirewall) "rate-limited SSH must disable unconditional openFirewall";
    assert lib.assertMsg (sshNoRlCfg.services.openssh.openFirewall && !(lib.hasInfix "--name SSH" sshNoRlCfg.networking.firewall.extraCommands)) "disabling SSH rateLimit must preserve openFirewall=true without SSH rate-limit rules";
    assert lib.assertMsg (lib.hasInfix "limit rate" sshNftCfg.networking.firewall.extraInputRules) "nftables SSH rate-limit rules must be present";
    assert lib.assertMsg (!vmCfg.services.openssh.enable && !(lib.hasInfix "--name SSH" vmCfg.networking.firewall.extraCommands)) "vm without openssh must not add SSH rules";
    # 8. Profile-gated NVIDIA / ASUS hibernate hooks
    assert lib.assertMsg (!(hasSleepHook intelCfg "nixos-nvidia-force-igpu")) "intel must not install force-igpu hook";
    assert lib.assertMsg (!(hasSleepHook intelCfg "nixos-kbd-backlight-hibernate")) "intel must not install kbd-backlight hook";
    assert lib.assertMsg (!(hasSleepHook amdCfg "nixos-nvidia-force-igpu")) "amd must not install force-igpu hook";
    assert lib.assertMsg (!(hasSleepHook amdCfg "nixos-kbd-backlight-hibernate")) "amd must not install kbd-backlight hook";
    assert lib.assertMsg (!(hasSleepHook vmCfg "nixos-nvidia-force-igpu")) "vm must not install force-igpu hook";
    assert lib.assertMsg (!(hasSleepHook vmCfg "nixos-kbd-backlight-hibernate")) "vm must not install kbd-backlight hook";
    assert lib.assertMsg (hasSleepHook nvidiaCfg "nixos-kbd-backlight-hibernate") "nvidia must install kbd-backlight hook";
    assert lib.assertMsg (!(hasSleepHook nvidiaCfg "nixos-nvidia-force-igpu")) "standalone nvidia must not install force-igpu hook";
    assert lib.assertMsg (hasSleepHook nvidiaLaptopCfg "nixos-nvidia-force-igpu") "nvidia-laptop must install force-igpu hook";
    assert lib.assertMsg (hasSleepHook nvidiaLaptopCfg "nixos-kbd-backlight-hibernate") "nvidia-laptop must install kbd-backlight hook";
    assert lib.assertMsg (hasSleepHook amdNvidiaHybridCfg "nixos-nvidia-force-igpu") "amd-nvidia-hybrid must install force-igpu hook";
    assert lib.assertMsg (hasSleepHook amdNvidiaHybridCfg "nixos-kbd-backlight-hibernate") "amd-nvidia-hybrid must install kbd-backlight hook";
      pkgs.runCommand "eval-system-polish" {} ''
        printf '%s\n' ${lib.escapeShellArgs drvs} > $out
      '';
}
