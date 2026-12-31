{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.login;
  fpEnabled = config.nixos.security.fingerprint.enable;
  faceAuthEnabled = config.nixos.security.faceAuth.enable;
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
    face_enabled = (sys.argv[4] if len(sys.argv) > 4 else "false") == "true"
    shim_path = Path("SddmShim.qml")
    text = shim_path.read_text(encoding="utf-8")

    # 1. Add unlocked guard on shim so password, fingerprint, and face never double-unlock.
    old_header = "    property bool configReady: false"
    new_header = (
        "    property bool configReady: false\n"
        "    property bool unlocked: false\n"
        "    function finishUnlock() {\n"
        "        if (unlocked) return;\n"
        "        unlocked = true;\n"
        "        if (fingerprintPam.active) fingerprintPam.abort();\n"
        "        if (facePam.active) facePam.abort();\n"
        "        if (pam.active) pam.abort();\n"
        "        fingerprintRetryTimer.stop();\n"
        "        faceRetryTimer.stop();\n"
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
        "\n    function wakeDisplay() {\n"
        '        Quickshell.execDetached(["sh", "-c", "command -v hyprctl >/dev/null 2>&1 && hyprctl monitors 2>/dev/null | grep -q \'dpmsStatus: 0\' && hyprctl eval \\"hl.dispatch(hl.dsp.dpms(\'on\'))\\" >/dev/null 2>&1 || true"]);\n'
        "    }\n\n"
        "    property int fingerprintFastFails: 0\n"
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
        "        onPamMessage: {\n"
        '            var msg = (message || "").toLowerCase();\n'
        '            if (msg.indexOf("failed to match") !== -1\n'
        '                || msg.indexOf("try again") !== -1\n'
        '                || msg.indexOf("swipe") !== -1) {\n'
        "                shim.wakeDisplay();\n"
        "            }\n"
        "        }\n\n"
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.fingerprintFastFails = 0;\n"
        "                shim.wakeDisplay();\n"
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
        "                    shim.wakeDisplay();\n"
        "                    shim.fingerprintFastFails = 0;\n"
        "                    fingerprintRetryTimer.interval = 1500;\n"
        "                }\n"
        "                fingerprintRetryTimer.restart();\n"
        "            }\n"
        "        }\n"
        "    }\n"
    )
    # 3b. Add concurrent non-blocking face (Howdy) PamContext capped at 3 attempts
    # with short backoff so the IR emitter LED does not blink indefinitely when away.
    face_enabled_qml = "true" if face_enabled else "false"
    face_block = (
        "\n    property int faceAttempts: 0\n"
        "    function startFace() {\n"
        f"        if (!{face_enabled_qml} || shim.unlocked || facePam.active || facePam.user === \"\" || shim.faceAttempts >= 3) return;\n"
        "        shim.faceAttempts += 1;\n"
        "        facePam.start();\n"
        "    }\n\n"
        "    Timer {\n"
        "        id: faceRetryTimer\n"
        "        interval: 2000\n"
        "        repeat: false\n"
        "        onTriggered: shim.startFace()\n"
        "    }\n\n"
        "    PamContext {\n"
        "        id: facePam\n"
        '        config: "nixos-lock-face"\n'
        '        user: Quickshell.env("USER") || ""\n\n'
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.faceAttempts = 0;\n"
        "                shim.finishUnlock();\n"
        "            } else if (!shim.unlocked && shim.faceAttempts < 3) {\n"
        "                faceRetryTimer.interval = 2000 * shim.faceAttempts;\n"
        "                faceRetryTimer.restart();\n"
        "            }\n"
        "        }\n"
        "    }\n"
    )
    anchor = "    onThemePathChanged: loadConfig(themePath)"
    assert anchor in text, "SddmShim.qml: onThemePathChanged anchor not found"
    text = text.replace(anchor, fp_block + face_block + "\n" + anchor, 1)

    old_init = "    Component.onCompleted: sessionEnumerator.running = true"
    new_init = (
        "    Component.onCompleted: {\n"
        "        sessionEnumerator.running = true;\n"
        "        shim.startFingerprint();\n"
        "        shim.startFace();\n"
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

    # 6. Respect declarative bar.clock24h across all qylock themes.
    # (Done via the shared qylockClockPatch script in installPhase.)

    shim_path.write_text(text, encoding="utf-8")
  '';

  qylockThemePatch = pkgs.writeText "qylock-theme-optimize.py" ''
    from pathlib import Path
    import sys

    themes_root = Path(sys.argv[1])
    if not themes_root.is_dir():
        sys.exit(0)

    # Disable the 1400ms fade-in across qylock themes that start at ui: 0
    # so both lockscreen and SDDM render completely on frame 1 without a flash.
    for main_qml in themes_root.rglob("Main.qml"):
        t = main_qml.read_text(encoding="utf-8")
        updated = t.replace("    property real ui: 0", "    property real ui: 1", 1)
        updated = updated.replace(
            "    Component.onCompleted: { fadeAnim.start() }",
            "    Component.onCompleted: {}",
            1,
        )
        if main_qml.parent.name == "field":
            updated = updated.replace(
                "asynchronous: true; opacity: root.ui",
                "asynchronous: false; opacity: root.ui",
                1,
            )
        if updated != t:
            main_qml.write_text(updated, encoding="utf-8")

    # Render a synchronous poster frame behind sword's 4K BackgroundVideo.qml
    # so the background shows immediately on frame 1 before FFmpeg decodes.
    sword_bg = themes_root / "sword" / "BackgroundVideo.qml"
    if sword_bg.is_file():
        bg_text = sword_bg.read_text(encoding="utf-8")
        anchor_vo = "    VideoOutput {"
        poster_qml = (
            "    Image {\n"
            "        anchors.fill: parent\n"
            '        source: Qt.resolvedUrl("poster.jpg")\n'
            "        fillMode: Image.PreserveAspectCrop\n"
            "        asynchronous: false\n"
            "        cache: true\n"
            "    }\n\n"
        )
        if anchor_vo in bg_text and "poster.jpg" not in bg_text:
            sword_bg.write_text(bg_text.replace(anchor_vo, poster_qml + anchor_vo, 1), encoding="utf-8")
  '';

  qylockClockPatch = pkgs.writeText "qylock-clock-12h.py" ''
    from pathlib import Path
    import re
    import sys

    root = Path(sys.argv[1])
    # In Qt QML, "h:mm" / "hh:mm" / "hh" WITHOUT "AP"/"ap" are still 24-hour!
    # Convert all 24h Qt.formatTime calls to locale-independent 12-hour math with AM/PM.
    hhmm_re = re.compile(r'Qt\.formatTime\(([^,]+),\s*["\'](?:HH|hh):mm["\']\)')
    hh_re = re.compile(r'Qt\.formatTime\(([^,]+),\s*["\'](?:HH|hh)["\']\)')
    # clockwork/{tape,orbital,neo-orbital} display curH directly with padStart.
    curh_re = re.compile(r'String\(((?:root\.)?curH)\)\.padStart\(2,\s*(["\']0["\'])\)')

    def repl_hhmm(m):
        expr = m.group(1).strip()
        return (
            '(function(d){if(d&&typeof d.getHours==="function"){'
            'var h=d.getHours();'
            'return (h%12||12)+":"+String(d.getMinutes()).padStart(2,"0")+" "+(h>=12?"PM":"AM");'
            '}return Qt.formatTime(d,"h:mm AP");})(' + expr + ')'
        )

    def repl_hh(m):
        expr = m.group(1).strip()
        return (
            '(function(d){if(d&&typeof d.getHours==="function"){'
            'return String(d.getHours()%12||12).padStart(2,"0");'
            '}return Qt.formatTime(d,"hh");})(' + expr + ')'
        )

    def repl_curh(m):
        expr = m.group(1)
        pad = m.group(2)
        return f'String({expr}%12||12).padStart(2,{pad})'

    for main_qml in root.rglob("Main.qml"):
        content = main_qml.read_text(encoding="utf-8")
        updated = hhmm_re.sub(repl_hhmm, content)
        updated = hh_re.sub(repl_hh, updated)
        updated = curh_re.sub(repl_curh, updated)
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
          if [ -f "$out/share/qylock/themes/sword/BackgroundVideo.qml" ]; then
            chmod +w "$out/share/qylock/themes/sword/BackgroundVideo.qml"
          fi
          if [ -f "$out/share/qylock/themes/sword/bg.mp4" ]; then
            chmod +w "$out/share/qylock/themes/sword"
            ${pkgs.ffmpeg}/bin/ffmpeg -nostdin -loglevel error -y \
              -i "$out/share/qylock/themes/sword/bg.mp4" \
              -frames:v 1 -vf "scale='min(1920,iw)':-2" -q:v 2 \
              "$out/share/qylock/themes/sword/poster.jpg"
          fi
          pushd "$out/share/qylock/shim" >/dev/null
          ${pkgs.python3}/bin/python3 ${sddmShimPatch} ${lib.boolToString fpEnabled} ${lib.escapeShellArg userFullName} ${lib.boolToString clock24h} ${lib.boolToString faceAuthEnabled}
          popd >/dev/null
          ${pkgs.python3}/bin/python3 ${qylockThemePatch} "$out/share/qylock/themes"
        ''
        + lib.optionalString (!clock24h) ''
          find "$out/share/qylock/themes" -name Main.qml -exec chmod +w {} +
          ${pkgs.python3}/bin/python3 ${qylockClockPatch} "$out/share/qylock/themes"
        ''
        + ''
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
        + ''
          find "$out/share/sddm/themes" -name Main.qml -exec chmod +w {} +
          if [ -f "$out/share/sddm/themes/sword/BackgroundVideo.qml" ]; then
            chmod +w "$out/share/sddm/themes/sword/BackgroundVideo.qml"
          fi
          if [ -f "$out/share/sddm/themes/sword/bg.mp4" ]; then
            chmod +w "$out/share/sddm/themes/sword"
            ${pkgs.ffmpeg}/bin/ffmpeg -nostdin -loglevel error -y \
              -i "$out/share/sddm/themes/sword/bg.mp4" \
              -frames:v 1 -vf "scale='min(1920,iw)':-2" -q:v 2 \
              "$out/share/sddm/themes/sword/poster.jpg"
          fi
          ${pkgs.python3}/bin/python3 ${qylockThemePatch} "$out/share/sddm/themes"
        ''
        + lib.optionalString (!clock24h) ''
          ${pkgs.python3}/bin/python3 ${qylockClockPatch} "$out/share/sddm/themes"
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
          pkgs.qt6.qtmultimedia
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
      sddm = {
        fprintAuth = false;
        howdy.enable = false;
        enableGnomeKeyring = true;
      };
      sddm-greeter = {
        fprintAuth = false;
        howdy.enable = false;
      };
    };
  };
}
