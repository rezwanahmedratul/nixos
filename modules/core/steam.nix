{
  config,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.services.steam;

  # Strip PrefersNonDefaultGPU and X-KDE-RunOnDiscreteGpu from Steam's
  # .desktop entries inside steam-unwrapped (where share/applications is a real
  # directory, and preserved across programs.steam.package's .override wrapper).
  steamUnwrappedPatched = pkgs.steam-unwrapped.overrideAttrs (prev: {
    postInstall =
      (prev.postInstall or "")
      + ''
        find "$out/share/applications" -name '*.desktop' -exec \
          sed -i \
            -e '/^PrefersNonDefaultGPU/d' \
            -e '/^X-KDE-RunOnDiscreteGpu/d' \
            {} +
      '';
  });

  steamPatched = pkgs.steam.override {
    steam-unwrapped = steamUnwrappedPatched;
  };
in {
  options.nixos.services.steam.enable = lib.mkEnableOption "Steam with gamescope, gamemode, mangohud, and Hyprland GPU flag stripping";

  config = lib.mkIf cfg.enable {
    hardware.steam-hardware.enable = true;

    programs = {
      steam = {
        enable = true;
        remotePlay.openFirewall = true;
        package = steamPatched;
      };
      gamescope.enable = true;
      gamemode.enable = true;
    };

    environment.systemPackages = with pkgs; [
      mangohud
      protonup-qt
    ];
  };
}
