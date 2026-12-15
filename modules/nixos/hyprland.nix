{
  config,
  lib,
  ...
}: let
  isVm = config.nixos.hardware.profile == "vm";
  softwareRender = isVm && config.nixos.hardware.vm.softwareRender;
in {
  programs.hyprland = {
    enable = true;
    withUWSM = false;
    xwayland.enable = true;
  };

  security.polkit.enable = true;

  # Hyprland NixOS module owns xdg.portal exclusively (xdg-desktop-portal-hyprland
  # via programs.hyprland.portalPackage + gtk fallback via wayland-session.nix).
  xdg.portal = {
    enable = true;
    configPackages = lib.mkDefault [config.programs.hyprland.package];
  };

  environment.sessionVariables =
    {
      NIXOS_OZONE_WL = "1";
      ELECTRON_OZONE_PLATFORM_HINT = "wayland";
      QT_QPA_PLATFORM = "wayland;xcb";
      QT_WAYLAND_DISABLE_WINDOWDECORATION = "1";
      GDK_BACKEND = "wayland,x11,*";
      CLUTTER_BACKEND = "wayland";
      MOZ_ENABLE_WAYLAND = "1";
      XDG_SESSION_TYPE = "wayland";
      XDG_CURRENT_DESKTOP = "Hyprland";
      XDG_SESSION_DESKTOP = "Hyprland";
    }
    // lib.optionalAttrs softwareRender {
      WLR_RENDERER_ALLOW_SOFTWARE = "1";
      LIBGL_ALWAYS_SOFTWARE = "1";
    };
}
