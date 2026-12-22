{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.login;
  themeCfg = config.nixos.theme;
  wallpaperSrc =
    if themeCfg.sddmWallpaper != null
    then themeCfg.sddmWallpaper
    else themeCfg.wallpaper;
  isDeclarativePath = p:
    builtins.isPath p || lib.hasPrefix builtins.storeDir (toString p);
  rawBgName =
    if lib.isDerivation wallpaperSrc
    then wallpaperSrc.name
    else builtins.baseNameOf wallpaperSrc;
  wallpaperFile =
    if lib.hasInfix " " rawBgName
    then
      pkgs.runCommand (lib.replaceStrings [" "] ["-"] rawBgName) {} ''
        cp ${lib.escapeShellArg "${wallpaperSrc}"} $out
      ''
    else wallpaperSrc;
  bgName =
    if lib.isDerivation wallpaperFile
    then wallpaperFile.name
    else builtins.baseNameOf wallpaperFile;
in {
  imports = [
    inputs.silentSDDM.nixosModules.default
  ];

  options.nixos.login = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable declarative SilentSDDM Wayland login manager.";
    };

    theme = lib.mkOption {
      type = lib.types.str;
      default = "catppuccin-mocha";
      description = "SilentSDDM theme name.";
    };

    scale = lib.mkOption {
      type = lib.types.number;
      default = 1.0;
      description = "Overall SilentSDDM UI scale multiplier.";
    };

    blur = lib.mkOption {
      type = lib.types.int;
      default = 15;
      description = "SilentSDDM login background blur radius (0 disables blur).";
    };

    brightness = lib.mkOption {
      type = lib.types.number;
      default = -0.15;
      description = "SilentSDDM login background brightness adjustment (-1.0 to 1.0).";
    };

    enableAnimations = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable SilentSDDM animations.";
    };

    profileIcons = lib.mkOption {
      type = lib.types.attrsOf (lib.types.either lib.types.path lib.types.str);
      default = {};
      description = "Mapping of user names to Declarative Layer avatar image paths.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = isDeclarativePath wallpaperSrc;
        message = "nixos.theme.sddmWallpaper (or fallback nixos.theme.wallpaper) must be a Declarative Layer path inside the Nix store, never a Runtime Layer $HOME path.";
      }
      {
        assertion = lib.all isDeclarativePath (lib.attrValues cfg.profileIcons);
        message = "nixos.login.profileIcons values must be Declarative Layer paths inside the Nix store, never Runtime Layer $HOME paths.";
      }
    ];

    programs.silentSDDM = {
      enable = true;
      theme = cfg.theme;
      wayland = {
        enable = true;
        compositor = "kwin";
      };
      backgrounds = {
        login-wallpaper = wallpaperFile;
      };
      profileIcons = cfg.profileIcons;
      settings = {
        "General" = {
          scale = cfg.scale;
          enable-animations = cfg.enableAnimations;
        };
        "LockScreen" = {
          display = true;
          background = bgName;
          use-background-color = false;
          blur = cfg.blur;
          brightness = cfg.brightness;
          saturation = 0.0;
        };
        "LockScreen.Clock" = {
          display = true;
          position = "center";
          align = "center";
          format = "h:mm AP";
          font-family = "RedHatDisplay";
          font-size = 76;
          font-weight = 800;
          color = "#f5f0ec";
        };
        "LockScreen.Date" = {
          display = true;
          format = "dddd, MMMM d";
          locale = "en_US";
          font-family = "RedHatDisplay";
          font-size = 16;
          font-weight = 500;
          color = "#dfd7d0";
          margin-top = -10;
        };
        "LockScreen.Message" = {
          display = true;
          position = "bottom-center";
          align = "center";
          text = "Press any key to sign in";
          font-family = "RedHatDisplay";
          font-size = 12;
          font-weight = 500;
          display-icon = false;
          color = "#d6cec7";
        };
        "LoginScreen" = {
          background = bgName;
          use-background-color = false;
          blur = cfg.blur;
          brightness = cfg.brightness;
          saturation = -0.05;
        };
        "LoginScreen.LoginArea" = {
          position = "center";
        };
        "LoginScreen.LoginArea.Avatar" = {
          shape = "circle";
          active-size = 136;
          inactive-size = 88;
          inactive-opacity = 0.45;
          active-border-size = 2;
          inactive-border-size = 0;
          active-border-color = "#e8d5c8";
          always-active = true;
        };
        "LoginScreen.LoginArea.Username" = {
          font-family = "RedHatDisplay";
          font-size = 18;
          font-weight = 600;
          color = "#f5f0ec";
          margin = 14;
        };
        "LoginScreen.LoginArea.PasswordInput" = {
          width = 240;
          height = 40;
          display-icon = true;
          font-family = "RedHatDisplay";
          font-size = 13;
          content-color = "#f5f0ec";
          background-color = "#1f1916";
          background-opacity = 0.72;
          border-size = 1;
          border-color = "#d6c3b7";
          border-radius-left = 20;
          border-radius-right = 20;
          margin-top = 12;
        };
        "LoginScreen.LoginArea.LoginButton" = {
          background-color = "#1f1916";
          background-opacity = 0.72;
          active-background-color = "#e8d5c8";
          active-background-opacity = 0.95;
          content-color = "#f5f0ec";
          active-content-color = "#1f1916";
          border-size = 1;
          border-color = "#d6c3b7";
          border-radius-left = 20;
          border-radius-right = 20;
          margin-left = 8;
        };
        "LoginScreen.LoginArea.Spinner" = {
          display-text = true;
          text = "Signing in";
          font-family = "RedHatDisplay";
          font-size = 13;
          color = "#f5f0ec";
        };
        "LoginScreen.LoginArea.WarningMessage" = {
          font-family = "RedHatDisplay";
          font-size = 12;
          normal-color = "#f0dfd6";
          warning-color = "#f5c97a";
          error-color = "#f2a29d";
          margin-top = 12;
        };
        "LoginScreen.MenuArea.Buttons" = {
          margin-bottom = 48;
          size = 34;
          border-radius = 17;
          spacing = 16;
          font-family = "RedHatDisplay";
        };
        "LoginScreen.MenuArea.Popups" = {
          background-color = "#1f1916";
          background-opacity = 0.88;
          active-option-background-color = "#3b302a";
          active-option-background-opacity = 0.95;
          content-color = "#f5f0ec";
          active-content-color = "#e8d5c8";
          border-size = 1;
          border-color = "#4e4139";
          font-family = "RedHatDisplay";
        };
        "LoginScreen.MenuArea.Session" = {
          display = false;
        };
        "LoginScreen.MenuArea.Layout" = {
          display = true;
          content-color = "#dfd7d0";
          active-background-color = "#e8d5c8";
          active-content-color = "#1f1916";
        };
        # SilentSDDM uses MenuArea.Keyboard for the qtvirtualkeyboard toggle button
        # (LoginScreen.VirtualKeyboard only styles the popup; MenuArea.VirtualKeyboard does not exist).
        "LoginScreen.MenuArea.Keyboard" = {
          display = true;
          content-color = "#dfd7d0";
          active-background-color = "#e8d5c8";
          active-content-color = "#1f1916";
        };
        "LoginScreen.MenuArea.Power" = {
          display = true;
          content-color = "#dfd7d0";
          active-background-color = "#e8d5c8";
          active-content-color = "#1f1916";
        };
      };
    };

    services.displayManager = {
      defaultSession = "hyprland";
      sessionPackages = lib.mkForce [
        (pkgs.runCommand "hyprland-sessions" {
            passthru.providedSessions = ["hyprland"];
          } ''
            mkdir -p $out/share/wayland-sessions
            cp ${config.programs.hyprland.package}/share/wayland-sessions/hyprland.desktop \
              $out/share/wayland-sessions/
          '')
      ];
    };

    security.pam.services = {
      sddm.fprintAuth = false;
      sddm-greeter.fprintAuth = false;
    };
  };
}
