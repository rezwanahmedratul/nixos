{
  lib,
  pkgs,
  self,
  checkLib,
}: let
  inherit (checkLib) mkHostOverride evalClean failedMessages;

  vmCfg = self.nixosConfigurations.vm.config;
  zbookCfg =
    if self.nixosConfigurations ? zbook
    then self.nixosConfigurations.zbook.config
    else null;

  dummyDevice = "/dev/disk/by-uuid/12cc9cc3-3f62-4502-8289-24d319724bbf";

  enabled16Cfg =
    (mkHostOverride [
      {
        nixos.swap.hibernation = {
          enable = true;
          sizeGB = 20;
          swapfilePath = "/swap/swapfile";
          resumeDevice = dummyDevice;
          resumeOffset = 12345678;
          ramGB = 16;
        };
      }
    ]).config;

  enabled32Cfg =
    (mkHostOverride [
      {
        nixos.swap.hibernation = {
          enable = true;
          sizeGB = 20;
          swapfilePath = "/swap/swapfile";
          resumeDevice = dummyDevice;
          resumeOffset = 87654321;
          ramGB = 32;
        };
      }
    ]).config;

  missingOffsetCfg =
    (mkHostOverride [
      {
        nixos.swap.hibernation = {
          enable = true;
          resumeDevice = dummyDevice;
          resumeOffset = null;
        };
      }
    ]).config;

  badPriorityCfg =
    (mkHostOverride [
      {
        nixos.swap.hibernation = {
          enable = true;
          resumeDevice = dummyDevice;
          resumeOffset = 12345678;
          zramPriority = 10;
          swapfilePriority = 100;
        };
      }
    ]).config;

  missingOffsetFailed = failedMessages missingOffsetCfg;
  badPriorityFailed = failedMessages badPriorityCfg;

  hasSwapfile = cfg: path: prio:
    builtins.any (s: s.device == path && s.priority == prio && (s.size or null) == null) cfg.swapDevices;

  hasSysPkg = cfg: prefix:
    builtins.any (p: lib.hasPrefix prefix (p.pname or p.name or "")) cfg.environment.systemPackages;

  zram16 = enabled16Cfg.services.zram-generator.settings.zram0;
  zram32 = enabled32Cfg.services.zram-generator.settings.zram0;

  drvs =
    [
      (evalClean "swap-disabled-vm" vmCfg)
      (evalClean "swap-enabled-16g" enabled16Cfg)
      (evalClean "swap-enabled-32g" enabled32Cfg)
    ]
    ++ lib.optional (zbookCfg != null) (evalClean "swap-zbook" zbookCfg);
in {
  eval-swap =
    # 1. Disabled by default (vm) and enabled with populated resumeOffset (zbook)
    assert lib.assertMsg (!vmCfg.nixos.swap.hibernation.enable) "swap hibernation must default to false";
    assert lib.assertMsg (!vmCfg.zramSwap.enable) "zramSwap must stay disabled when swap.hibernation.enable = false";
    assert lib.assertMsg (vmCfg.boot.resumeDevice == "") "boot.resumeDevice must remain empty when disabled";
    assert lib.assertMsg (!(lib.any (p: lib.hasPrefix "resume_offset=" p) vmCfg.boot.kernelParams)) "kernelParams must not contain resume_offset when disabled";
    assert lib.assertMsg (!(vmCfg.fileSystems ? "/swap")) "/swap mount must not exist when disabled";
    assert lib.assertMsg (hasSysPkg vmCfg "nixos-setup-hibernation") "nixos-setup-hibernation helper must be installed";
    assert lib.assertMsg (
      zbookCfg
      == null
      || (
        zbookCfg.nixos.swap.hibernation.enable
        && zbookCfg.nixos.swap.hibernation.resumeDevice == dummyDevice
        && zbookCfg.nixos.swap.hibernation.resumeOffset == 17048832
        && zbookCfg.nixos.swap.hibernation.sizeGB == 20
        && zbookCfg.zramSwap.enable
        && lib.elem "resume_offset=17048832" zbookCfg.boot.kernelParams
        && hasSwapfile zbookCfg "/swap/swapfile" 10
      )
    ) "zbook must wire hibernation enabled with resumeOffset 17048832, zramSwap, and /swap/swapfile";
    # 2. Enabled <=16 GiB RAM (zstd, priority 100, discard=pages, capped at 16 GiB)
    assert lib.assertMsg enabled16Cfg.zramSwap.enable "zramSwap must be enabled when swap.hibernation.enable = true";
    assert lib.assertMsg (enabled16Cfg.zramSwap.priority == 100) "zramSwap priority must default to 100";
    assert lib.assertMsg (enabled16Cfg.zramSwap.algorithm == "zstd") "<=16 GiB must select zstd";
    assert lib.assertMsg (enabled16Cfg.zramSwap.memoryMax == 16 * 1024 * 1024 * 1024) "zramSwap memoryMax must cap at 16 GiB";
    assert lib.assertMsg (zram16.options == "discard=pages") "zram0 must set options = discard=pages";
    assert lib.assertMsg (zram16.swap-priority == 100) "zram0 swap-priority must be 100";
    assert lib.assertMsg (hasSwapfile enabled16Cfg "/swap/swapfile" 10) "swapfile must be mounted with priority 10 and no NixOS size override";
    assert lib.assertMsg (enabled16Cfg.fileSystems ? "/swap" && enabled16Cfg.fileSystems."/swap".fsType == "btrfs" && lib.elem "subvol=swap" enabled16Cfg.fileSystems."/swap".options && !(lib.elem "nodatacow" enabled16Cfg.fileSystems."/swap".options)) "/swap must mount btrfs subvol=swap without global nodatacow mount option";
    assert lib.assertMsg (enabled16Cfg.boot.resumeDevice == dummyDevice) "boot.resumeDevice must match resumeDevice";
    assert lib.assertMsg (lib.elem "resume_offset=12345678" enabled16Cfg.boot.kernelParams) "kernelParams must include resume_offset";
    assert lib.assertMsg (enabled16Cfg.boot.kernel.sysctl."vm.swappiness" == 100) "vm.swappiness must be 100";
    assert lib.assertMsg (enabled16Cfg.boot.kernel.sysctl."vm.page-cluster" == 0) "vm.page-cluster must be 0";
    # 3. Enabled >16 GiB RAM (lzo-rle)
    assert lib.assertMsg (enabled32Cfg.zramSwap.algorithm == "lzo-rle") ">16 GiB must select lzo-rle";
    assert lib.assertMsg (zram32.compression-algorithm == "lzo-rle") "zram0 compression-algorithm must be lzo-rle on >16 GiB";
    assert lib.assertMsg (lib.elem "resume_offset=87654321" enabled32Cfg.boot.kernelParams) "kernelParams must include resume_offset for 32 GiB host";
    # 4. Assertions fail loudly on invalid configuration
    assert lib.assertMsg (lib.any (m: lib.hasInfix "resumeOffset" m) missingOffsetFailed) "enabling hibernation without resumeOffset must fail assertion";
    assert lib.assertMsg (lib.any (m: lib.hasInfix "zramPriority" m) badPriorityFailed) "zramPriority <= swapfilePriority must fail assertion";
      pkgs.runCommand "eval-swap" {} ''
        printf '%s\n' ${lib.escapeShellArgs drvs} > $out
      '';
}
