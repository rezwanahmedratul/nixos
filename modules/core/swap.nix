{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.swap.hibernation;
  swapDir = builtins.dirOf cfg.swapfilePath;
  resolvedAlgorithm =
    if cfg.zramAlgorithm != null
    then cfg.zramAlgorithm
    else if cfg.ramGB != null && cfg.ramGB > 16
    then "lzo-rle"
    else "zstd";
  setupHibernation = pkgs.writeShellApplication {
    name = "nixos-setup-hibernation";
    runtimeInputs = [
      pkgs.btrfs-progs
      pkgs.coreutils
      pkgs.e2fsprogs
      pkgs.findutils
      pkgs.gawk
      pkgs.gnugrep
      pkgs.gnused
      pkgs.util-linux
    ];
    text = lib.removePrefix "#!/usr/bin/env bash\n" (builtins.readFile ../../scripts/setup-hibernation.sh);
  };
in {
  options.nixos.swap.hibernation = {
    enable = lib.mkEnableOption "dual-tier ZRAM + CoW-disabled btrfs swapfile for RAM spillover and hibernation";

    sizeGB = lib.mkOption {
      type = lib.types.ints.positive;
      default = 20;
      description = "Target size in GiB of the btrfs swapfile created by nixos-setup-hibernation.";
    };

    swapfilePath = lib.mkOption {
      type = lib.types.nonEmptyStr;
      default = "/swap/swapfile";
      description = "Absolute path to the CoW-disabled btrfs swapfile (must live in a dedicated subvolume directory).";
    };

    subvolume = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = "swap";
      description = "Btrfs subvolume name mounted at the parent directory of swapfilePath (null to skip generating fileSystems mount).";
    };

    resumeDevice = lib.mkOption {
      type = lib.types.nullOr lib.types.nonEmptyStr;
      default = null;
      example = "/dev/disk/by-uuid/12cc9cc3-3f62-4502-8289-24d319724bbf";
      description = "Block device path (prefer /dev/disk/by-uuid/...) containing the btrfs swapfile.";
    };

    resumeOffset = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      description = "Physical resume offset printed by `btrfs inspect-internal map-swapfile -r <swapfile>`, or null until initialized.";
    };

    ramGB = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = null;
      description = "Host RAM size in GiB used to choose ZRAM compression defaults (<=16 GiB: zstd, >16 GiB: lzo-rle).";
    };

    zramPriority = lib.mkOption {
      type = lib.types.int;
      default = 100;
      description = "Swap priority for ZRAM (higher than swapfilePriority so ZRAM handles everyday pressure).";
    };

    swapfilePriority = lib.mkOption {
      type = lib.types.int;
      default = 10;
      description = "Swap priority for the btrfs swapfile (lower than zramPriority so it absorbs spillover and backs hibernation).";
    };

    zramMemoryPercent = lib.mkOption {
      type = lib.types.ints.positive;
      default = 50;
      description = "Maximum percentage of RAM exposed as ZRAM swap.";
    };

    zramMemoryMaxGB = lib.mkOption {
      type = lib.types.nullOr lib.types.ints.positive;
      default = 16;
      description = "Maximum ZRAM size cap in GiB (combined with zramMemoryPercent via min()).";
    };

    zramAlgorithm = lib.mkOption {
      type = lib.types.nullOr (lib.types.enum [
        "zstd"
        "lzo-rle"
        "lz4"
        "lz4hc"
        "lzo"
        "842"
      ]);
      default = null;
      description = "Optional explicit ZRAM compression algorithm override.";
    };

    swappiness = lib.mkOption {
      type = lib.types.ints.between 0 200;
      default = 150;
      description = "Kernel vm.swappiness tuning (150 recommended for ZRAM-first paging).";
    };

    pageCluster = lib.mkOption {
      type = lib.types.ints.between 0 15;
      default = 0;
      description = "Kernel vm.page-cluster tuning (0 disables swap readahead for low-latency ZRAM faults).";
    };
  };

  config = lib.mkMerge [
    {
      # Always install the idempotent one-time setup helper so users can run
      # `sudo nixos-setup-hibernation` before flipping `hibernationEnable = true`.
      environment.systemPackages = [setupHibernation];
    }
    (lib.mkIf cfg.enable {
      assertions = [
        {
          assertion = cfg.resumeDevice != null;
          message = "nixos.swap.hibernation.resumeDevice must be set (prefer /dev/disk/by-uuid/...) when hibernation is enabled.";
        }
        {
          assertion = cfg.resumeOffset != null;
          message = "nixos.swap.hibernation.resumeOffset must be set when hibernation is enabled. Run `sudo nixos-setup-hibernation` (or `sudo ./scripts/setup-hibernation.sh`), paste the printed resumeOffset, or keep enable = false until initialized.";
        }
        {
          assertion = cfg.zramPriority > cfg.swapfilePriority;
          message = "nixos.swap.hibernation.zramPriority (${toString cfg.zramPriority}) must be greater than swapfilePriority (${toString cfg.swapfilePriority}) so ZRAM handles everyday pressure before spilling to disk.";
        }
        {
          assertion = lib.hasPrefix "/" cfg.swapfilePath && swapDir != "/";
          message = "nixos.swap.hibernation.swapfilePath (${cfg.swapfilePath}) must be an absolute path inside a dedicated subvolume directory (e.g. /swap/swapfile).";
        }
      ];

      zramSwap = {
        enable = true;
        priority = cfg.zramPriority;
        algorithm = resolvedAlgorithm;
        memoryPercent = cfg.zramMemoryPercent;
        memoryMax =
          if cfg.zramMemoryMaxGB != null
          then cfg.zramMemoryMaxGB * 1024 * 1024 * 1024
          else null;
      };

      # Default `discard` implies discard=once at boot (synchronous full-device
      # scan blocking swap.target). discard=pages frees pages dynamically at runtime.
      services.zram-generator.settings.zram0.options = "discard=pages";

      # Note: `nodatacow` is a btrfs filesystem-wide mount option that is ignored
      # on remount (or would disable CoW across /, /nix, and /home if mounted first).
      # CoW is disabled strictly per-subvolume (`chattr +C /swap`) and per-file
      # (`btrfs filesystem mkswapfile`) by scripts/setup-hibernation.sh.
      fileSystems = lib.mkIf (cfg.subvolume != null) {
        ${swapDir} = {
          device = cfg.resumeDevice;
          fsType = "btrfs";
          options = [
            "subvol=${cfg.subvolume}"
            "noatime"
          ];
          neededForBoot = false;
        };
      };

      swapDevices = [
        {
          device = cfg.swapfilePath;
          priority = cfg.swapfilePriority;
          # No `size`: swapfile is pre-created with CoW disabled via
          # `btrfs filesystem mkswapfile` so NixOS never recreates a CoW file.
        }
      ];

      boot.resumeDevice = lib.mkIf (cfg.resumeOffset != null) cfg.resumeDevice;
      boot.kernelParams = lib.optional (cfg.resumeOffset != null) "resume_offset=${toString cfg.resumeOffset}";
      boot.kernel.sysctl = {
        "vm.swappiness" = cfg.swappiness;
        "vm.page-cluster" = cfg.pageCluster;
        "vm.watermark_boost_factor" = 0;
      };
    })
  ];
}
