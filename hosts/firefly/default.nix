{...}: {
  imports = [
    ../../profiles/intel
    ./hardware.nix
  ];

  nixos = {
    host = "firefly";
    user = "ratul";

    locale.timeZone = "Asia/Dhaka";
    network.hostId = "5ab03f50";
    power.backend = "ppd";
    terminal.default = "alacritty";
    security.fingerprint.enable = true;
    idle.enable = true;

    hyprland = {
      monitors = ["eDP-1, 1920x1200@60, 0x0, 1.20"];
      blur.enable = true;
      shadow.enable = true;
      animations.enable = true;
      touchpad.enable = true;
    };

    login = {
      blur = 15;
      brightness = -0.15;
      enableAnimations = true;
    };

    apps = {
      antigravity.enable = true;
      ai.geminiCli.enable = true;
    };
  };
}
