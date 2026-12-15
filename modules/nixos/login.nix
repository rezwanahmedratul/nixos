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
