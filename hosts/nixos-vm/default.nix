{...}: {
  imports = [
    ../../profiles/vm
    ./hardware.nix
  ];

  nixos = {
    host = "nixos-vm";
    user = "ratul";

    locale = {
      timeZone = "Asia/Dhaka";
      keyMap = "us";
    };
    services.openssh.enable = true;

    power.backend = "none";
    terminal.default = "alacritty";

    hyprland = {
      monitors = ["Virtual-1, 1920x1080@60, auto, 1"];
      keyboardLayout = "us";
      keyboardVariant = "";
      touchpad.enable = false;
    };
  };
}
