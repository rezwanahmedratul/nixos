{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  cfg = config.nixos.login;
  fpEnabled = config.nixos.security.fingerprint.enable;
  qylockBuilders = inputs.qylock.legacyPackages.${pkgs.stdenv.hostPlatform.system};

  sddmShimPatch = pkgs.writeText "qylock-sddm-shim-pam.py" ''
    from pathlib import Path
    import sys

    fp_enabled = sys.argv[1] == "true"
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

    # 3. Add concurrent non-blocking fingerprint PamContext (active only when host enables fingerprint).
    fp_enabled_qml = "true" if fp_enabled else "false"
    fp_block = (
        "\n    Timer {\n"
        "        id: fingerprintRetryTimer\n"
        "        interval: 1500\n"
        "        repeat: false\n"
        "        onTriggered: {\n"
        f"            if ({fp_enabled_qml} && !shim.unlocked && !fingerprintPam.active) {{\n"
        "                fingerprintPam.start();\n"
        "            }\n"
        "        }\n"
        "    }\n\n"
        "    PamContext {\n"
        "        id: fingerprintPam\n"
        '        config: "nixos-lock-fingerprint"\n'
        '        user: Quickshell.env("USER") || ""\n\n'
        "        onCompleted: (result) => {\n"
        "            if (result === PamResult.Success) {\n"
        "                shim.finishUnlock();\n"
        "            } else if (!shim.unlocked) {\n"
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
        f"        if ({fp_enabled_qml} && fingerprintPam.user !== \"\") {{\n"
        "            fingerprintPam.start();\n"
        "        }\n"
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

    shim_path.write_text(text, encoding="utf-8")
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
          pushd "$out/share/qylock/shim" >/dev/null
          ${pkgs.python3}/bin/python3 ${sddmShimPatch} ${lib.boolToString fpEnabled}
          popd >/dev/null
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
