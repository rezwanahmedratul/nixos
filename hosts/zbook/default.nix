# Live Host definition for zbook (auto-discovered by flake.nix).
# Host-specific settings live in ./variables.nix and ./hardware.nix.
{...}: let
  vars = import ./variables.nix;
in {
  imports = [
    # Pick one Profile:
    #   intel | amd | nvidia | nvidia-laptop | amd-nvidia-hybrid | vm
    ../../profiles/intel
    ./hardware.nix
  ];

  # Uncomment after creating secrets/secrets.yaml with `sops secrets/secrets.yaml`:
  sops.defaultSopsFile = ../../secrets/secrets.yaml;

  nixos = {
    host = vars.host;
    user = vars.user;
    userFullName = vars.userFullName;

    locale = {
      timeZone = vars.timeZone;
      keyMap = vars.consoleKeyMap;
    };

    network.hotspot.enable = vars.hotspotEnable;

    git = {
      userName = vars.gitUsername;
      userEmail = vars.gitEmail;
    };

    power.backend = vars.powerBackend;
    nix = {
      maxJobs = vars.nixMaxJobs;
      cores = vars.nixCores;
    };
    hardware.smartd.enable = vars.smartdEnable;
    terminal.default = vars.defaultTerminal;
    security = {
      fingerprint.enable = vars.fingerprintEnable;
      fprintTui.enable = vars.fprintTuiEnable;
      faceAuth = {
        enable = vars.faceAuthEnable;
        devicePath = vars.faceAuthDevicePath;
        sudoPolkit.enable = vars.faceAuthSudoPolkitEnable;
      };
      githubAccessToken.enable = vars.githubAccessTokenEnable;
      wallhavenApiKey.enable = vars.wallhavenApiKeyEnable;
    };
    idle.enable = vars.idleEnable;
    swap.hibernation = {
      enable = vars.hibernationEnable;
      sizeGB = vars.hibernationSizeGB;
      swapfilePath = vars.hibernationSwapfilePath;
      resumeDevice = vars.hibernationResumeDevice;
      resumeOffset = vars.hibernationResumeOffset;
      ramGB = vars.hibernationRamGB;
    };
    bar = vars.bar;
    weather = vars.weather;
    theme = vars.theme;
    desktopShell = vars.desktopShell;

    # Required when using nvidia-laptop or amd-nvidia-hybrid Profiles (PCI:B:D:F decimal):
    # hardware.nvidia.prime = {
    #   intelBusId = "PCI:0:2:0"; # for nvidia-laptop
    #   # amdgpuBusId = "PCI:5:0:0"; # for amd-nvidia-hybrid
    #   nvidiaBusId = "PCI:1:0:0";
    # };

    # Login Screen (SDDM) & Lockscreen (qylock)
    login = {
      enable = vars.loginEnable;
      theme = vars.loginTheme;
      themeOptions = vars.loginThemeOptions;
    };

    hyprland = {
      monitors = vars.monitors;
      keyboardLayout = vars.keyboardLayout;
      keyboardVariant = vars.keyboardVariant;
      blur.enable = vars.hyprBlurEnable;
      shadow.enable = vars.hyprShadowEnable;
      animations.enable = vars.hyprAnimationsEnable;
      touchpad.enable = vars.hyprTouchpadEnable;
      gapsIn = vars.hyprGapsIn;
      gapsOut = vars.hyprGapsOut;
      borderSize = vars.hyprBorderSize;
      rounding = vars.hyprRounding;
    };

    apps = {
      antigravity.enable = vars.antigravityEnable;
      vscode.enable = vars.vscodeEnable;
      libreoffice.enable = vars.libreofficeEnable;
      telegram.enable = vars.telegramEnable;
      localsend.enable = vars.localsendEnable;
      obsStudio.enable = vars.obsStudioEnable;
      abDownloadManager.enable = vars.abDownloadManagerEnable;
      altersend.enable = vars.altersendEnable;
      t3code.enable = vars.t3codeEnable;
      ai = {
        claudeCode.enable = vars.claudeCodeEnable;
        openCode.enable = vars.openCodeEnable;
        geminiCli.enable = vars.geminiCliEnable;
      };
    };

    services = {
      openssh.enable = vars.opensshEnable;
      cloudflareWarp.enable = vars.cloudflareWarpEnable;
      docker.enable = vars.dockerEnable;
      kdeconnect.enable = vars.kdeconnectEnable;
      modemManager.enable = vars.modemManagerEnable;
      crashWatch.enable = vars.crashWatchEnable;
      avahi.enable = vars.avahiEnable;
      gvfs.enable = vars.gvfsEnable;
      udisks2.enable = vars.udisks2Enable;
      printing.enable = vars.printingEnable;
      steam.enable = vars.steamEnable;
      virtManager.enable = vars.virtManagerEnable;
      nfs.enable = vars.nfsEnable;
      syncthing.enable = vars.syncthingEnable;
      thunar.enable = vars.thunarEnable;
      flatpak = {
        enable = vars.flatpakEnable;
        packages = vars.flatpakPackages;
      };
    };
  };
}
