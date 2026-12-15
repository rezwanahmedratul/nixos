{lib, ...}: {
  nixos = {
    hardware = {
      profile = "vm";
      vm.guestServices.enable = lib.mkDefault true;
      smartd.enable = lib.mkDefault false;
      gpu.noHardwareCursors = lib.mkDefault 1;
    };

    hyprland = {
      monitors = lib.mkDefault ["Virtual-1, 1920x1080@60, auto, 1"];
      blur.enable = lib.mkDefault false;
      shadow.enable = lib.mkDefault false;
      touchpad.enable = lib.mkDefault false;
    };

    login = {
      blur = lib.mkDefault 0;
      enableAnimations = lib.mkDefault false;
    };

    security.fingerprint.enable = lib.mkDefault false;
    idle.enable = lib.mkDefault false;
  };
}
