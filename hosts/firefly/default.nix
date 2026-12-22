{...}: let
  vars = import ./variables.nix;
in {
  imports = [
    ../../profiles/intel
    ./hardware.nix
  ];

  nixos = {
    host = vars.host;
    user = vars.user;

    locale.timeZone = vars.timeZone;
    network.hostId = vars.hostId;
    power.backend = vars.powerBackend;
    terminal.default = vars.defaultTerminal;
    security.fingerprint.enable = vars.fingerprintEnable;
    idle.enable = vars.idleEnable;

    hyprland = {
      monitors = vars.monitors;
      blur.enable = vars.hyprBlurEnable;
      shadow.enable = vars.hyprShadowEnable;
      animations.enable = vars.hyprAnimationsEnable;
      touchpad.enable = vars.hyprTouchpadEnable;
    };

    login = {
      blur = vars.loginBlur;
      brightness = vars.loginBrightness;
      enableAnimations = vars.loginEnableAnimations;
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
