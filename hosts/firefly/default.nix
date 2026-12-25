{...}: let
  vars = import ./variables.nix;
in {
  imports = [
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

    git = {
      userName = vars.gitUsername;
      userEmail = vars.gitEmail;
    };

    power.backend = vars.powerBackend;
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
    bar = vars.bar;
    weather = vars.weather;
    theme = vars.theme;
    desktopShell = vars.desktopShell;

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
      ai = {
        claudeCode.enable = vars.claudeCodeEnable;
        openCode.enable = vars.openCodeEnable;
        geminiCli.enable = vars.geminiCliEnable;
      };
    };

    services = {
      openssh.enable = vars.opensshEnable;
      cloudflareWarp.enable = vars.cloudflareWarpEnable;
      omniroute.enable = vars.omnirouteEnable;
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
