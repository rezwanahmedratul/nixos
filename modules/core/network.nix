{
  config,
  lib,
  ...
}: let
  sshCfg = config.nixos.services.openssh;
  sshRl = sshCfg.rateLimit;
  sshPorts = config.services.openssh.ports;
  nftPerMinute = let
    scaled = (sshRl.hitCount * 60) / sshRl.seconds;
  in
    if scaled < 1
    then 1
    else scaled;
in {
  options.nixos = {
    network = {
      hostId = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional 8-hex-character networking.hostId.";
      };

      networkmanager.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable NetworkManager.";
      };
    };

    services = {
      cloudflareWarp.enable = lib.mkEnableOption "Cloudflare WARP client service";
      modemManager.enable = lib.mkEnableOption "ModemManager for cellular/WWAN modems";
      openssh = {
        enable = lib.mkEnableOption "OpenSSH server with firewall port open";
        rateLimit = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description = "Rate-limit incoming SSH connections in the firewall when openssh.enable is true.";
          };
          seconds = lib.mkOption {
            type = lib.types.ints.positive;
            default = 30;
            description = "Sliding window in seconds for SSH connection rate limiting.";
          };
          hitCount = lib.mkOption {
            type = lib.types.ints.positive;
            default = 6;
            description = "Maximum new SSH connections allowed per source IP within seconds.";
          };
        };
      };
    };
  };

  config = {
    networking = {
      hostName = config.nixos.host;
      hostId = lib.mkIf (config.nixos.network.hostId != null) config.nixos.network.hostId;
      networkmanager.enable = lib.mkDefault config.nixos.network.networkmanager.enable;
      # Beats NetworkManager's mkDefault true (priority 1000) while still allowing normal host overrides.
      modemmanager.enable = lib.mkOverride 900 config.nixos.services.modemManager.enable;
      firewall = lib.mkIf (sshCfg.enable && sshRl.enable) {
        extraCommands = lib.mkIf (!config.networking.nftables.enable) (
          lib.concatMapStringsSep "\n" (port: ''
            ip46tables -A nixos-fw -p tcp --dport ${toString port} -m conntrack --ctstate NEW -m recent --set --name SSH
            ip46tables -A nixos-fw -p tcp --dport ${toString port} -m conntrack --ctstate NEW -m recent --update --seconds ${toString sshRl.seconds} --hitcount ${toString (sshRl.hitCount + 1)} --name SSH -j nixos-fw-log-refuse
            ip46tables -A nixos-fw -p tcp --dport ${toString port} -m conntrack --ctstate NEW -j nixos-fw-accept
          '')
          sshPorts
        );
        extraInputRules = lib.mkIf config.networking.nftables.enable (
          lib.concatMapStringsSep "\n" (
            port: ''
              tcp dport ${toString port} ct state new meter ssh_rl4_${toString port} { ip saddr timeout ${toString (sshRl.seconds * 2)}s limit rate ${toString nftPerMinute}/minute burst ${toString sshRl.hitCount} packets } accept comment "rate-limited SSH (IPv4)"
              tcp dport ${toString port} ct state new meter ssh_rl6_${toString port} { ip6 saddr timeout ${toString (sshRl.seconds * 2)}s limit rate ${toString nftPerMinute}/minute burst ${toString sshRl.hitCount} packets } accept comment "rate-limited SSH (IPv6)"''
          )
          sshPorts
        );
      };
    };

    hardware.bluetooth = {
      enable = lib.mkDefault true;
      powerOnBoot = lib.mkDefault true;
      settings.General = {
        Experimental = true;
      };
    };

    systemd.services.NetworkManager-wait-online.enable = lib.mkDefault false;

    services.cloudflare-warp.enable = lib.mkIf config.nixos.services.cloudflareWarp.enable true;

    services.openssh = lib.mkIf sshCfg.enable {
      enable = true;
      openFirewall = !sshRl.enable;
      settings = {
        PermitRootLogin = lib.mkDefault "no";
        # Keep PasswordAuthentication enabled by default so hosts without
        # pre-seeded SSH keys are not locked out; set false per host for key-only auth.
        PasswordAuthentication = lib.mkDefault true;
        KbdInteractiveAuthentication = lib.mkDefault false;
      };
    };
  };
}
