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

  silentSDDMPatch = pkgs.writeText "silentsddm-unified-login.py" ''
    from pathlib import Path

    main_path = Path("Main.qml")
    main = main_path.read_text(encoding="utf-8")

    # 1. Load live wallpaper from /var/lib/nixos-login/current-wallpaper first,
    #    falling back to the declarative backgrounds/<name> file in /nix/store.
    old_bg_props = (
        '            property string tsource: root.state === "lockState" ? '
        'Config.lockScreenBackground : Config.loginScreenBackground'
    )
    new_bg_props = (
        old_bg_props
        + '\n            property string liveWallpaper: "file:///var/lib/nixos-login/current-wallpaper"'
        + '\n            property bool liveWallpaperFailed: false'
    )
    assert old_bg_props in main, "Main.qml: tsource property not found"
    main = main.replace(old_bg_props, new_bg_props, 1)

    old_source = '            source: !isVideo ? "backgrounds/" + tsource : ""\n            cache: true'
    new_source = (
        '            source: !isVideo ? (liveWallpaperFailed ? ("backgrounds/" + tsource) : liveWallpaper) : ""\n'
        '            cache: false'
    )
    assert old_source in main, "Main.qml: background source binding not found"
    main = main.replace(old_source, new_source, 1)

    old_status = (
        '            onStatusChanged: {\n'
        '                if (status === Image.Error) {\n'
        '                    if (source !== "backgrounds/default.jpg" && source !== "") {'
    )
    new_status = (
        '            onStatusChanged: {\n'
        '                if (status === Image.Error) {\n'
        '                    if (!liveWallpaperFailed && source.toString() === liveWallpaper) {\n'
        '                        liveWallpaperFailed = true;\n'
        '                    } else if (source !== "backgrounds/default.jpg" && source !== "") {'
    )
    assert old_status in main, "Main.qml: onStatusChanged handler not found"
    main = main.replace(old_status, new_status, 1)

    # 2. Focus password input immediately when booting directly into loginState.
    old_init = '    Component.onCompleted: {\n        if (keyboard)\n            capsLockOn = keyboard.capsLock;\n    }'
    new_init = (
        '    Component.onCompleted: {\n'
        '        if (keyboard)\n'
        '            capsLockOn = keyboard.capsLock;\n'
        '        if (root.state === "loginState")\n'
        '            Qt.callLater(loginScreen.resetFocus);\n'
        '    }'
    )
    assert old_init in main, "Main.qml: Component.onCompleted not found"
    main = main.replace(old_init, new_init, 1)

    # 3. Hide lockScreen completely when in loginState so it cannot intercept events.
    old_lock = '                enabled: root.state === "lockState"\n                onLoginRequested:'
    new_lock = (
        '                enabled: root.state === "lockState"\n'
        '                visible: root.state === "lockState"\n'
        '                onLoginRequested:'
    )
    assert old_lock in main, "Main.qml: lockScreen enabled line not found"
    main = main.replace(old_lock, new_lock, 1)

    main_path.write_text(main, encoding="utf-8")

    login_path = Path("components/LoginScreen.qml")
    login = login_path.read_text(encoding="utf-8")

    # 4. Embed clock + date header above the avatar in a single centered stack.
    old_width = (
        '        width: Config.loginAreaPosition === "left" || Config.loginAreaPosition === "right" '
        '? (Config.avatarActiveSize + Config.usernameMargin + loginArea.width) : userSelector.width'
    )
    new_width = (
        '        width: Config.loginAreaPosition === "left" || Config.loginAreaPosition === "right" '
        '? (Config.avatarActiveSize + Config.usernameMargin + loginArea.width) '
        ': Math.max(userSelector.width, clockHeader.implicitWidth)'
    )
    assert old_width in login, "LoginScreen.qml: loginContainer width binding not found"
    login = login.replace(old_width, new_width, 1)

    old_user_sel_anchor = (
        '            Component.onCompleted: {\n'
        '                anchors.top = parent.top;\n'
        '                if (Config.loginAreaPosition === "left") {'
    )
    clock_qml = """        ColumnLayout {
            id: clockHeader
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Config.dateMarginTop
            visible: Config.clockDisplay || Config.dateDisplay

            Text {
                id: loginClockTime
                visible: Config.clockDisplay
                font.pixelSize: Config.clockFontSize * Config.automaticScale(Screen.devicePixelRatio)
                font.weight: Config.clockFontWeight
                font.family: Config.clockFontFamily
                color: Config.clockColor
                Layout.alignment: Qt.AlignHCenter

                function updateTime() {
                    text = new Date().toLocaleString(Qt.locale(Config.dateLocale), Config.clockFormat);
                }
            }

            Text {
                id: loginClockDate
                visible: Config.dateDisplay
                font.pixelSize: Config.dateFontSize * Config.automaticScale(Screen.devicePixelRatio)
                font.family: Config.dateFontFamily
                font.weight: Config.dateFontWeight
                color: Config.dateColor
                Layout.alignment: Qt.AlignHCenter

                function updateDate() {
                    text = new Date().toLocaleString(Qt.locale(Config.dateLocale), Config.dateFormat);
                }
            }

            Timer {
                id: loginClockTimer
                interval: 1000
                repeat: true
                running: true
                onTriggered: {
                    loginClockTime.updateTime();
                    loginClockDate.updateDate();
                }
            }

            Component.onCompleted: {
                loginClockTime.updateTime();
                loginClockDate.updateDate();
            }

            Component.onDestruction: {
                if (loginClockTimer)
                    loginClockTimer.stop();
            }
        }

        UserSelector {"""
    assert "        UserSelector {" in login, "LoginScreen.qml: UserSelector block not found"
    login = login.replace("        UserSelector {", clock_qml, 1)

    new_user_sel_anchor = (
        '            Component.onCompleted: {\n'
        '                anchors.top = clockHeader.bottom;\n'
        '                anchors.topMargin = Math.round(14 * Config.automaticScale(Screen.devicePixelRatio));\n'
        '                if (Config.loginAreaPosition === "left") {'
    )
    assert old_user_sel_anchor in login, "LoginScreen.qml: userSelector anchors not found"
    login = login.replace(old_user_sel_anchor, new_user_sel_anchor, 1)

    login_path.write_text(login, encoding="utf-8")
  '';

  patchedSilentSDDM = (pkgs.callPackage "${inputs.silentSDDM}/nix/package.nix" {}).overrideAttrs (old: {
    installPhase =
      (old.installPhase or "")
      + ''
        chmod +w "$out/share/sddm/themes/silent/Main.qml" "$out/share/sddm/themes/silent/components/LoginScreen.qml"
        pushd "$out/share/sddm/themes/silent" >/dev/null
        ${pkgs.python3}/bin/python3 ${silentSDDMPatch}
        popd >/dev/null
      '';
  });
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
      package = patchedSilentSDDM;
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
          font-size = 42;
          font-weight = 800;
          color = "#f5f0ec";
        };
        "LockScreen.Date" = {
          display = true;
          format = "dddd, MMMM d";
          locale = "en_US";
          font-family = "RedHatDisplay";
          font-size = 9;
          font-weight = 500;
          color = "#dfd7d0";
          margin-top = -4;
        };
        "LockScreen.Message" = {
          display = false;
          position = "bottom-center";
          align = "center";
          text = "Press any key to sign in";
          font-family = "RedHatDisplay";
          font-size = 10;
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
          margin = -1;
        };
        "LoginScreen.LoginArea.Avatar" = {
          shape = "circle";
          active-size = 48;
          inactive-size = 32;
          inactive-opacity = 0.45;
          active-border-size = 1;
          inactive-border-size = 0;
          active-border-color = "#e8d5c8";
          always-active = true;
        };
        "LoginScreen.LoginArea.Username" = {
          font-family = "RedHatDisplay";
          font-size = 10;
          font-weight = 600;
          color = "#f5f0ec";
          margin = 5;
        };
        "LoginScreen.LoginArea.PasswordInput" = {
          width = 120;
          height = 20;
          display-icon = true;
          font-family = "RedHatDisplay";
          font-size = 8;
          content-color = "#f5f0ec";
          background-color = "#1f1916";
          background-opacity = 0.72;
          border-size = 1;
          border-color = "#d6c3b7";
          border-radius-left = 10;
          border-radius-right = 10;
          margin-top = 4;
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
          border-radius-left = 10;
          border-radius-right = 10;
          margin-left = 4;
        };
        "LoginScreen.LoginArea.Spinner" = {
          display-text = true;
          text = "Signing in";
          font-family = "RedHatDisplay";
          font-size = 8;
          color = "#f5f0ec";
        };
        "LoginScreen.LoginArea.WarningMessage" = {
          font-family = "RedHatDisplay";
          font-size = 8;
          normal-color = "#f0dfd6";
          warning-color = "#f5c97a";
          error-color = "#f2a29d";
          margin-top = 4;
        };
        "LoginScreen.MenuArea.Buttons" = {
          margin-bottom = 18;
          size = 18;
          border-radius = 9;
          spacing = 8;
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

    systemd.tmpfiles.rules = [
      "d /var/lib/nixos-login 0755 ${config.nixos.user} users -"
    ];

    security.pam.services = {
      sddm.fprintAuth = false;
      sddm-greeter.fprintAuth = false;
    };
  };
}
