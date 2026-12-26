{
  config,
  lib,
  ...
}: let
  isVm = config.nixos.hardware.profile == "vm";
  softwareRender = isVm && config.nixos.hardware.vm.softwareRender;
in {
  options.nixos = {
    hyprland = {
      monitors = lib.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [", preferred, auto, 1"];
        description = "Hyprland monitor definitions ('output, mode, position, scale').";
      };

      blur.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland window and layer blur.";
      };

      shadow.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland window drop shadows.";
      };

      animations.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland animations.";
      };

      autoSoftwareFallback = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Detect CPU/software rendering at startup (e.g. llvmpipe/softpipe or missing GPU driver) and automatically disable animations, blur, and shadows.";
      };

      touchpad.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable Hyprland touchpad settings and gestures.";
      };

      gapsIn = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 4;
        description = "Default Hyprland inner gap between windows (general.gaps_in).";
      };

      gapsOut = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 4;
        description = "Default Hyprland outer gap to screen edges (general.gaps_out).";
      };

      borderSize = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 0;
        description = "Default Hyprland window border thickness (general.border_size).";
      };

      rounding = lib.mkOption {
        type = lib.types.ints.unsigned;
        default = 12;
        description = "Default Hyprland window corner radius (decoration.rounding).";
      };
    };

    idle = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable hypridle idle timeouts (dim, lock, DPMS off, suspend) for this Host.";
      };

      dimTimeout = lib.mkOption {
        type = lib.types.int;
        default = 150;
        description = "Idle timeout in seconds before dimming the display backlight.";
      };

      lockTimeout = lib.mkOption {
        type = lib.types.int;
        default = 300;
        description = "Idle timeout in seconds before locking the Desktop Shell session.";
      };

      dpmsTimeout = lib.mkOption {
        type = lib.types.int;
        default = 330;
        description = "Idle timeout in seconds before turning displays off via DPMS.";
      };

      suspendTimeout = lib.mkOption {
        type = lib.types.int;
        default = 900;
        description = "Idle timeout in seconds before suspending the Host.";
      };
    };
  };

  config = {
    programs.hyprland = {
      enable = true;
      withUWSM = false;
      xwayland.enable = true;
    };

    # Required for the Desktop Shell On-Screen Keyboard (works on Wayland + XWayland).
    programs.ydotool.enable = true;
    users.users.${config.nixos.user}.extraGroups = ["ydotool"];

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

    # Widen logind's inhibitor delay window to 15s so the lock-before-sleep user
    # service can lock WlSessionLock and verify `secure == true` before suspend.
    # Lower HoldoffTimeoutSec from systemd's 30s default so closing the lid shortly
    # after waking still suspends and locks immediately.
    services.logind.settings.Login = {
      InhibitDelayMaxSec = 15;
      HoldoffTimeoutSec = 2;
      HandleLidSwitch = "suspend";
      HandleLidSwitchExternalPower = lib.mkDefault "suspend";
      HandleLidSwitchDocked = "ignore";
      HandlePowerKey = "ignore";
    };
  };
}
