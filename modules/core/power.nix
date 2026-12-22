{
  config,
  lib,
  ...
}: let
  backend = config.nixos.power.backend;
in {
  options.nixos.power = {
    backend = lib.mkOption {
      type = lib.types.enum [
        "ppd"
        "tlp"
        "auto-cpufreq"
        "none"
      ];
      default = "none";
      description = "Power management backend service for this Host (ppd, tlp, auto-cpufreq, or none).";
    };
  };

  config.services = {
    upower.enable = true;

    power-profiles-daemon.enable = backend == "ppd";

    tlp = {
      enable = backend == "tlp";
      settings = lib.mkIf (backend == "tlp") {
        TLP_AUTO_SWITCH = 0;
        TLP_DEFAULT_MODE = "SAV";

        CPU_DRIVER_OPMODE_ON_AC = "active";
        CPU_DRIVER_OPMODE_ON_BAT = "active";
        CPU_DRIVER_OPMODE_ON_SAV = "active";

        CPU_SCALING_GOVERNOR_ON_AC = "performance";
        CPU_SCALING_GOVERNOR_ON_BAT = "powersave";
        CPU_SCALING_GOVERNOR_ON_SAV = "powersave";

        CPU_ENERGY_PERF_POLICY_ON_AC = "balance_performance";
        CPU_ENERGY_PERF_POLICY_ON_BAT = "balance_power";
        CPU_ENERGY_PERF_POLICY_ON_SAV = "balance-power";

        CPU_MIN_PERF_ON_AC = 0;
        CPU_MAX_PERF_ON_AC = 100;
        CPU_MIN_PERF_ON_BAT = 0;
        CPU_MAX_PERF_ON_BAT = 50;
        CPU_MIN_PERF_ON_SAV = 0;
        CPU_MAX_PERF_ON_SAV = 50;

        CPU_BOOST_ON_AC = 1;
        CPU_BOOST_ON_BAT = 0;
        CPU_BOOST_ON_SAV = 0;

        CPU_HWP_DYN_BOOST_ON_AC = 1;
        CPU_HWP_DYN_BOOST_ON_BAT = 0;
        CPU_HWP_DYN_BOOST_ON_SAV = 0;

        PLATFORM_PROFILE_ON_AC = "performance";
        PLATFORM_PROFILE_ON_BAT = "low-power";
        PLATFORM_PROFILE_ON_SAV = "low-power";
      };
    };

    auto-cpufreq = {
      enable = backend == "auto-cpufreq";
      settings = lib.mkIf (backend == "auto-cpufreq") {
        charger = {
          governor = "performance";
          turbo = "auto";
        };
        battery = {
          governor = "powersave";
          turbo = "never";
        };
      };
    };
  };
}
