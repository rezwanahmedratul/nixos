{
  lib,
  pkgs,
  vmCfg,
  physicalCfg,
  sddmOverrideCfg,
}: let
  vmSessionPaths = map (p: "${p}") vmCfg.services.displayManager.sessionPackages;
  physicalSessionPaths = map (p: "${p}") physicalCfg.services.displayManager.sessionPackages;
  vmThemePkg = vmCfg.programs.silentSDDM.package';
  physicalThemePkg = physicalCfg.programs.silentSDDM.package';
  overrideThemePkg = sddmOverrideCfg.programs.silentSDDM.package';
in
  pkgs.runCommand "login-check" {
    nativeBuildInputs = [pkgs.python3];
  } ''
    set -euo pipefail

    check_sessions() {
      local label="$1"
      shift
      local found_hyprland=0
      for pkg in "$@"; do
        if [ -f "$pkg/share/wayland-sessions/hyprland.desktop" ]; then
          found_hyprland=1
        fi
        if [ -e "$pkg/share/wayland-sessions/hyprland-uwsm.desktop" ]; then
          echo "FAIL ($label): hyprland-uwsm.desktop must not exist in $pkg" >&2
          exit 1
        fi
      done
      if [ "$found_hyprland" -ne 1 ]; then
        echo "FAIL ($label): hyprland.desktop missing from sessionPackages" >&2
        exit 1
      fi
    }

    check_sessions "vm" ${lib.concatMapStringsSep " " lib.escapeShellArg vmSessionPaths}
    check_sessions "physical" ${lib.concatMapStringsSep " " lib.escapeShellArg physicalSessionPaths}

    python3 - \
      ${lib.escapeShellArg "${vmThemePkg}"} \
      ${lib.escapeShellArg "${physicalThemePkg}"} \
      ${lib.escapeShellArg "${overrideThemePkg}"} <<'PY'
    import configparser
    import pathlib
    import sys

    vm_pkg, phys_pkg, ovr_pkg = [pathlib.Path(p) for p in sys.argv[1:4]]

    def load_theme(pkg: pathlib.Path):
        theme_dir = pkg / "share/sddm/themes/silent"
        meta = (theme_dir / "metadata.desktop").read_text(encoding="utf-8")
        assert "ConfigFile=configs/catppuccin-mocha.conf" in meta, f"Unexpected metadata.desktop in {pkg}: {meta}"
        conf_path = theme_dir / "configs/catppuccin-mocha.conf"
        raw = conf_path.read_text(encoding="utf-8")
        for forbidden in ("/home/", "$HOME", "XDG_STATE_HOME", "current-wallpaper"):
            assert forbidden not in raw, f"Forbidden runtime reference {forbidden!r} found in {conf_path}"
        cp = configparser.ConfigParser(strict=False, interpolation=None)
        cp.read_string(raw)
        return theme_dir, cp

    def val(cp, section, key):
        return cp.get(section, key).strip().strip('"')

    for label, pkg, exp_blur, exp_anim, exp_bg in [
        ("vm", vm_pkg, "0", "false", "tree.png"),
        ("physical", phys_pkg, "15", "true", "tree.png"),
        ("override", ovr_pkg, "0", "false", "granite_waves.png"),
    ]:
        theme_dir, cp = load_theme(pkg)
        assert float(val(cp, "General", "scale")) == 1.0, f"{label}: unexpected scale {val(cp, 'General', 'scale')}"
        assert val(cp, "General", "enable-animations") == exp_anim, f"{label}: expected enable-animations={exp_anim}"
        assert val(cp, "LockScreen", "display") == "false", f"{label}: LockScreen.display must be false for unified login screen"
        assert val(cp, "LockScreen.Clock", "font-size") == "42", f"{label}: Clock font-size must remain 42"
        assert val(cp, "LockScreen.Message", "display") == "false", f"{label}: LockScreen.Message.display must be false"
        assert val(cp, "LoginScreen", "background") == exp_bg, f"{label}: expected background={exp_bg}, got {val(cp, 'LoginScreen', 'background')}"
        assert val(cp, "LoginScreen", "use-background-color") == "false", f"{label}: use-background-color must be false"
        assert val(cp, "LoginScreen", "blur") == exp_blur, f"{label}: expected blur={exp_blur}"
        assert abs(float(val(cp, "LoginScreen", "brightness")) - (-0.15)) < 1e-6, f"{label}: expected brightness=-0.15, got {val(cp, 'LoginScreen', 'brightness')}"
        assert val(cp, "LoginScreen.LoginArea", "position") == "center", f"{label}: LoginArea.position must be center"
        assert val(cp, "LoginScreen.LoginArea", "margin") == "-1", f"{label}: LoginArea.margin must be -1"
        assert val(cp, "LoginScreen.LoginArea.Avatar", "shape") == "circle", f"{label}: Avatar.shape must be circle"
        assert val(cp, "LoginScreen.LoginArea.Avatar", "active-size") == "48", f"{label}: Avatar active-size must be 48"
        assert val(cp, "LoginScreen.LoginArea.PasswordInput", "width") == "120", f"{label}: PasswordInput width must be 120"
        assert val(cp, "LoginScreen.LoginArea.PasswordInput", "height") == "20", f"{label}: PasswordInput height must be 20"
        assert val(cp, "LoginScreen.MenuArea.Session", "display") == "false", f"{label}: MenuArea.Session.display must be false"
        assert val(cp, "LoginScreen.MenuArea.Power", "display") == "true", f"{label}: MenuArea.Power.display must be true"
        assert val(cp, "LoginScreen.MenuArea.Keyboard", "display") == "true", f"{label}: MenuArea.Keyboard.display must be true"
        assert val(cp, "LoginScreen.MenuArea.Layout", "display") == "true", f"{label}: MenuArea.Layout.display must be true"
        assert val(cp, "LoginScreen.LoginArea.Username", "font-family") == "RedHatDisplay", f"{label}: Username font must be RedHatDisplay"
        assert val(cp, "LoginScreen.LoginArea.PasswordInput", "font-family") == "RedHatDisplay", f"{label}: PasswordInput font must be RedHatDisplay"
        main_qml = (theme_dir / "Main.qml").read_text(encoding="utf-8")
        assert "file:///var/lib/nixos-login/current-wallpaper" in main_qml, f"{label}: Main.qml missing live wallpaper path"
        assert "liveWallpaperFailed" in main_qml, f"{label}: Main.qml missing declarative wallpaper fallback"
        assert "Qt.callLater(loginScreen.resetFocus)" in main_qml, f"{label}: Main.qml missing auto-focus"
        login_qml = (theme_dir / "components/LoginScreen.qml").read_text(encoding="utf-8")
        assert "id: clockHeader" in login_qml, f"{label}: LoginScreen.qml missing unified clockHeader"
        bg_file = theme_dir / "backgrounds" / exp_bg
        assert bg_file.is_file(), f"{label}: missing background file {bg_file}"
    PY

    touch $out
  ''
