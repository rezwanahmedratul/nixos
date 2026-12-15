# Template Host definition — never built directly (hosts/default is excluded
# from flake.nix auto-discovery). Copy this directory to hosts/<hostname>/ or
# run ./install-nixos.sh to generate a real Host with hardware.nix.
{...}: {
  imports = [
    # Pick one Profile:
    #   intel | amd | nvidia | nvidia-laptop | amd-nvidia-hybrid | vm
    ../../profiles/intel
    ./hardware.nix
  ];

  nixos = {
    host = "change-me";
    user = "change-me";

    locale = {
      timeZone = "UTC";
      keyMap = "us";
    };

    # Optional Git identity configured in Home Manager when non-null:
    # git = {
    #   userName = "Your Name";
    #   userEmail = "you@example.com";
    # };

    # Power backend: "ppd" (laptop default for Desktop Shell), "tlp", "auto-cpufreq", or "none"
    power.backend = "none";
    terminal.default = "alacritty";

    # Required when using nvidia-laptop or amd-nvidia-hybrid Profiles (PCI:B:D:F decimal):
    # hardware.nvidia.prime = {
    #   intelBusId = "PCI:0:2:0"; # for nvidia-laptop
    #   # amdgpuBusId = "PCI:5:0:0"; # for amd-nvidia-hybrid
    #   nvidiaBusId = "PCI:1:0:0";
    # };

    hyprland = {
      monitors = [", preferred, auto, 1"];
      keyboardLayout = "us";
      keyboardVariant = "";
      blur.enable = false;
      shadow.enable = false;
      animations.enable = true;
      touchpad.enable = false;
    };
  };
}
