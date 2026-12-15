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
          display = false;
        };
        "LoginScreen" = {
          background = bgName;
          use-background-color = false;
          blur = cfg.blur;
          brightness = cfg.brightness;
        };
        "LoginScreen.LoginArea" = {
          position = "center";
        };
        "LoginScreen.LoginArea.Avatar" = {
          shape = "circle";
        };
        "LoginScreen.LoginArea.Username" = {
          font-family = "RedHatDisplay";
        };
        "LoginScreen.LoginArea.PasswordInput" = {
          font-family = "RedHatDisplay";
        };
        "LoginScreen.MenuArea.Session" = {
          display = false;
        };
        "LoginScreen.MenuArea.Layout" = {
          display = true;
        };
        # SilentSDDM uses MenuArea.Keyboard for the qtvirtualkeyboard toggle button
        # (LoginScreen.VirtualKeyboard only styles the popup; MenuArea.VirtualKeyboard does not exist).
        "LoginScreen.MenuArea.Keyboard" = {
          display = true;
        };
        "LoginScreen.MenuArea.Power" = {
          display = true;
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
