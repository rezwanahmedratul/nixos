{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.login;
  fpEnabled = config.nixos.security.fingerprint.enable;
  clock24h = config.nixos.bar.clock24h;
  userFullName =
    if config.nixos.userFullName != null
    then config.nixos.userFullName
    else "";
  qylockBuilders = inputs.qylock.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  sddmShimPatch = pkgs.writeText "qylock-sddm-shim-pam.py" ''
    import json
    from pathlib import Path
    import sys

    fp_enabled = sys.argv[1] == "true"
    full_name = sys.argv[2] if len(sys.argv) > 2 else ""
    clock_24h = (sys.argv[3] if len(sys.argv) > 3 else "true") == "true"
    shim_path = Path("SddmShim.qml")
    text = shim_path.read_text(encoding="utf-8")

    # 1. Add unlocked guard on shim so password and fingerprint never double-unlock.
    old_header = "    property bool configReady: false"
    new_header = (
        "    property bool configReady: false\n"
        "    property bool unlocked: false\n"
        "    function finishUnlock() {\n"
        "        if (unlocked) return;\n"
        "        unlocked = true;\n"
        "        if (fingerprintPam.active) fingerprintPam.abort();\n"
        "        if (pam.active) pam.abort();\n"
        "        fingerprintRetryTimer.stop();\n"
        "        shim.sddm.loginSucceeded();\n"
        '        Quickshell.execDetached(["loginctl", "unlock-session"]);\n'
        "    }"
    )
    assert old_header in text, "SddmShim.qml: configReady property not found"
    text = text.replace(old_header, new_header, 1)

    # 2. Pin password PamContext to nixos-lock-password and route success through finishUnlock().
    old_pam = (
        "    PamContext {\n"
        "        id: pam\n"
        '        property string pendingPassword: ""'
    )
    new_pam = (
        "    PamContext {\n"
        "        id: pam\n"
        '        config: "nixos-lock-password"\n'
        '        property string pendingPassword: ""'
    )
    assert old_pam in text, "SddmShim.qml: PamContext block not found"
    text = text.replace(old_pam, new_pam, 1)

    old_completed = (
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.sddm.loginSucceeded();\n"
        '                Quickshell.execDetached(["loginctl", "unlock-session"]);\n'
        "                // Notify success handlers\n"
        "            } else {\n"
        "                shim.sddm.loginFailed();\n"
        "            }\n"
        "        }"
    )
    new_completed = (
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.finishUnlock();\n"
        "            } else {\n"
        "                shim.sddm.loginFailed();\n"
        "            }\n"
        "        }"
    )
    assert old_completed in text, "SddmShim.qml: onCompleted handler not found"
    text = text.replace(old_completed, new_completed, 1)

    # 3. Add concurrent non-blocking fingerprint PamContext (active only when host enables fingerprint)
    # with fast-failure backoff so instant fprintd/USB errors do not spin-loop and prevent fprintd idle reset.
    fp_enabled_qml = "true" if fp_enabled else "false"
    fp_block = (
        "\n    property int fingerprintFastFails: 0\n"
        "    property double fingerprintStartedAt: 0\n"
        "    function startFingerprint() {\n"
        f"        if (!{fp_enabled_qml} || shim.unlocked || fingerprintPam.active || fingerprintPam.user === \"\") return;\n"
        "        fingerprintStartedAt = Date.now();\n"
        "        fingerprintPam.start();\n"
        "    }\n\n"
        "    Timer {\n"
        "        id: fingerprintRetryTimer\n"
        "        interval: 1500\n"
        "        repeat: false\n"
        "        onTriggered: shim.startFingerprint()\n"
        "    }\n\n"
        "    PamContext {\n"
        "        id: fingerprintPam\n"
        '        config: "nixos-lock-fingerprint"\n'
        '        user: Quickshell.env("USER") || ""\n\n'
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.fingerprintFastFails = 0;\n"
        "                shim.finishUnlock();\n"
        "            } else if (!shim.unlocked) {\n"
        "                var elapsed = Date.now() - shim.fingerprintStartedAt;\n"
        "                if (elapsed < 2000) {\n"
        "                    shim.fingerprintFastFails += 1;\n"
        "                    if (shim.fingerprintFastFails >= 5) {\n"
        "                        return;\n"
        "                    }\n"
        "                    fingerprintRetryTimer.interval = Math.min(30000, 1500 * Math.pow(2, shim.fingerprintFastFails - 1));\n"
        "                } else {\n"
        "                    shim.fingerprintFastFails = 0;\n"
        "                    fingerprintRetryTimer.interval = 1500;\n"
        "                }\n"
        "                fingerprintRetryTimer.restart();\n"
        "            }\n"
        "        }\n"
        "    }\n"
    )
    anchor = "    onThemePathChanged: loadConfig(themePath)"
    assert anchor in text, "SddmShim.qml: onThemePathChanged anchor not found"
    text = text.replace(anchor, fp_block + "\n" + anchor, 1)

    old_init = "    Component.onCompleted: sessionEnumerator.running = true"
    new_init = (
        "    Component.onCompleted: {\n"
        "        sessionEnumerator.running = true;\n"
        "        shim.startFingerprint();\n"
        "    }"
    )
    assert old_init in text, "SddmShim.qml: Component.onCompleted not found"
    text = text.replace(old_init, new_init, 1)

    # 4. Write/remove $XDG_RUNTIME_DIR/nixos-qylock-secure when WlSessionLock.secure changes
    # so lock-before-sleep waits for confirmed lock instead of a fixed sleep.
    lock_shell_path = Path("../lock_shell.qml")
    lock_text = lock_shell_path.read_text(encoding="utf-8")
    old_lock = "                id: lock\n                locked: shellRoot.sessionLocked"
    new_lock = (
        "                id: lock\n"
        "                locked: shellRoot.sessionLocked\n"
        "                onSecureChanged: {\n"
        '                    var rt = Quickshell.env("XDG_RUNTIME_DIR");\n'
        "                    if (!rt) return;\n"
        '                    var path = rt + "/nixos-qylock-secure";\n'
        "                    if (secure) {\n"
        '                        Quickshell.execDetached(["touch", path]);\n'
        "                    } else {\n"
        '                        Quickshell.execDetached(["rm", "-f", path]);\n'
        "                    }\n"
        "                }\n"
        "                Component.onDestruction: {\n"
        '                    var rt = Quickshell.env("XDG_RUNTIME_DIR");\n'
        "                    if (rt) {\n"
        '                        Quickshell.execDetached(["rm", "-f", rt + "/nixos-qylock-secure"]);\n'
        "                    }\n"
        "                }"
    )
    assert old_lock in lock_text, "lock_shell.qml: WlSessionLock block not found"
    lock_shell_path.write_text(lock_text.replace(old_lock, new_lock, 1), encoding="utf-8")

    # 4b. Show declarative userFullName (GECOS) on lockscreen instead of bare username.
    if full_name:
        old_real_name = 'realName: Quickshell.env("USER") || "Traveler",'
        new_real_name = f"realName: {json.dumps(full_name)},"
        assert old_real_name in text, "SddmShim.qml: realName field not found"
        text = text.replace(old_real_name, new_real_name, 1)

    # 5. Disable the field theme's 1400ms teal fade-in and async background load
    # so the lockscreen renders cleanly on frame 1 when resuming without a flash.
    field_main = Path("../themes/field/Main.qml")
    if field_main.is_file():
        field_text = field_main.read_text(encoding="utf-8")
        field_text = field_text.replace("    property real ui: 0", "    property real ui: 1", 1)
        field_text = field_text.replace(
            "    Component.onCompleted: { fadeAnim.start() }",
            "    Component.onCompleted: {}",
            1,
        )
        field_text = field_text.replace(
            "asynchronous: true; opacity: root.ui",
            "asynchronous: false; opacity: root.ui",
            1,
        )
        field_main.write_text(field_text, encoding="utf-8")

    # 6. Respect declarative bar.clock24h across all qylock themes.
    if not clock_24h:
        import re
        fmt_re = re.compile(r'(Qt\.formatTime\([^,]+,\s*)"HH:mm"(\))')
        for main_qml in Path("../themes").rglob("Main.qml"):
            content = main_qml.read_text(encoding="utf-8")
            updated = fmt_re.sub(r'\1"h:mm"\2', content)
            if updated != content:
                main_qml.write_text(updated, encoding="utf-8")

    shim_path.write_text(text, encoding="utf-8")
  '';

  sddmClockPatch = pkgs.writeText "qylock-sddm-clock.py" ''
    from pathlib import Path
    import re
    import sys

    root = Path(sys.argv[1])
    fmt_re = re.compile(r'(Qt\.formatTime\([^,]+,\s*)"HH:mm"(\))')
    for main_qml in root.rglob("Main.qml"):
        content = main_qml.read_text(encoding="utf-8")
        updated = fmt_re.sub(r'\1"h:mm"\2', content)
        if updated != content:
            main_qml.write_text(updated, encoding="utf-8")
  '';

  patchedQylockQuickshell =
    (qylockBuilders.mkQuickshell {
      defaultTheme = cfg.theme;
      themeOptions = cfg.themeOptions;
    }).overrideAttrs (old: {
      installPhase =
        (old.installPhase or "")
        + ''
          chmod +w "$out/share/qylock/shim/SddmShim.qml" "$out/share/qylock/lock_shell.qml"
          find "$out/share/qylock/themes" -name Main.qml -exec chmod +w {} +
          pushd "$out/share/qylock/shim" >/dev/null
          ${pkgs.python3}/bin/python3 ${sddmShimPatch} ${lib.boolToString fpEnabled} ${lib.escapeShellArg userFullName} ${lib.boolToString clock24h}
          popd >/dev/null

          # Expose QtMultimedia backend plugins (FFmpeg/GStreamer) so video themes
          # like sword render on the lockscreen instead of failing with
          # "No QtMultimedia backends found".
          chmod +w "$out/bin/qylock-lock"
          substituteInPlace "$out/bin/qylock-lock" \
            --replace-fail \
              'exec "' \
              'export QT_PLUGIN_PATH="${pkgs.qt6.qtmultimedia}/lib/qt-6/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
          exec "'
        '';
    });

  patchedQylockSddmThemes =
    (qylockBuilders.mkSddmThemes {
      themeOptions = cfg.themeOptions;
    }).overrideAttrs (old: {
      installPhase =
        (old.installPhase or "")
        + lib.optionalString (!clock24h) ''
          find "$out/share/sddm/themes" -name Main.qml -exec chmod +w {} +
          ${pkgs.python3}/bin/python3 ${sddmClockPatch} "$out/share/sddm/themes"
        '';
    });
in {
  imports = [
    inputs.qylock.nixosModules.default
  ];

  options.nixos.login = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Whether to enable declarative qylock SDDM Login Screen and Quickshell Lockscreen.";
    };

    theme = lib.mkOption {
      type = lib.types.str;
      default = "material-you-dark";
      description = "qylock theme directory name under themes/.";
    };

    themeOptions = lib.mkOption {
      type = lib.types.attrs;
      default = {};
      description = "Optional per-theme configuration passed through to programs.qylock.themeOptions.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.displayManager = {
      sddm = {
        enable = true;
        extraPackages = [
          (lib.hiPrio patchedQylockSddmThemes)
        ];
        wayland = {
          enable = true;
          compositor = "kwin";
        };
        settings.Theme = {
          CursorTheme = "Bibata-Modern-Ice";
          CursorSize = 24;
        };
      };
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

    programs.qylock = {
      enable = true;
      theme = cfg.theme;
      sddm.enable = true;
      # Install our split-PAM patched qylock-quickshell wrapper below instead.
      quickshell.enable = false;
      themeOptions = cfg.themeOptions;
    };

    # Required system-wide for qylock video backgrounds to render on NixOS.
    environment.systemPackages = with pkgs.gst_all_1; [
      patchedQylockQuickshell
      (lib.hiPrio patchedQylockSddmThemes)
      pkgs.bibata-cursors
      gstreamer
      gst-plugins-base
      gst-plugins-good
      gst-plugins-bad
      gst-plugins-ugly
    ];

    security.pam.services = {
      sddm.fprintAuth = false;
      sddm-greeter.fprintAuth = false;
    };
  };
}
