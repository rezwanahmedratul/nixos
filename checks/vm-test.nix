{
  inputs,
  lib,
  pkgs,
  self,
}:
pkgs.testers.runNixOSTest {
  name = "nixos-rice-vm-integration";

  node = {
    specialArgs = {
      inherit inputs self;
    };
    pkgsReadOnly = false;
  };

  nodes.vm = {lib, ...}: {
    imports = [
      ../modules/nixos
      inputs.home-manager.nixosModules.home-manager
      ../hosts/vm
      {
        nixpkgs.overlays = [self.overlays.default];
      }
    ];

    # qemu-vm.nix manages the test VM disk layout and boot without systemd-boot.
    nixos.boot.systemdBoot.enable = lib.mkForce false;

    virtualisation = {
      memorySize = 2048;
      cores = 2;
    };
  };

  testScript = ''
    import configparser
    import json
    import re

    vm.start()
    vm.wait_for_unit("multi-user.target")
    vm.wait_for_unit("systemd-logind.service")
    vm.wait_for_unit("home-manager-ratul.service")

    # 1. SilentSDDM Declarative Layer
    sddm_conf_raw = vm.succeed("cat /etc/sddm.conf.d/00-nixos.conf")
    sddm_cp = configparser.ConfigParser(strict=False, interpolation=None)
    sddm_cp.read_string(sddm_conf_raw)
    assert sddm_cp.get("Theme", "Current").strip() == "silent", f"Expected Theme.Current=silent, got: {sddm_conf_raw}"
    assert sddm_cp.get("General", "DisplayServer").strip() == "wayland", f"Expected DisplayServer=wayland, got: {sddm_conf_raw}"
    assert "kwin_wayland" in sddm_cp.get("Wayland", "CompositorCommand"), f"Expected kwin_wayland compositor, got: {sddm_conf_raw}"
    assert sddm_cp.get("General", "InputMethod").strip() == "qtvirtualkeyboard", f"Expected InputMethod=qtvirtualkeyboard, got: {sddm_conf_raw}"

    meta_raw = vm.succeed("cat /run/current-system/sw/share/sddm/themes/silent/metadata.desktop")
    assert "ConfigFile=configs/catppuccin-mocha.conf" in meta_raw, f"Expected catppuccin-mocha config in metadata.desktop: {meta_raw}"

    theme_conf_raw = vm.succeed("cat /run/current-system/sw/share/sddm/themes/silent/configs/catppuccin-mocha.conf")
    theme_cp = configparser.ConfigParser(strict=False, interpolation=None)
    theme_cp.read_string(theme_conf_raw)
    assert theme_cp.get("LockScreen", "display").strip() == "false", "SilentSDDM LockScreen.display must be false"
    assert theme_cp.get("LoginScreen.MenuArea.Session", "display").strip() == "false", "SilentSDDM MenuArea.Session.display must be false"
    assert theme_cp.get("General", "enable-animations").strip() == "false", "vm SilentSDDM enable-animations must be false"
    assert theme_cp.get("LoginScreen", "blur").strip() == "0", "vm SilentSDDM blur must be 0"

    # 2. Display Manager Session Packages (hyprland.desktop present, hyprland-uwsm.desktop absent)
    dm_unit = vm.succeed("systemctl cat display-manager.service")
    assert "sddm" in dm_unit, f"display-manager.service must belong to sddm: {dm_unit}"
    session_dir = sddm_cp.get("Wayland", "SessionDir").strip()
    sessions = vm.succeed(f"ls -1 {session_dir}").splitlines()
    assert "hyprland.desktop" in sessions, f"hyprland.desktop missing from {session_dir}: {sessions}"
    assert "hyprland-uwsm.desktop" not in sessions, f"hyprland-uwsm.desktop must be absent from {session_dir}: {sessions}"
    vm.fail("test -e /run/current-system/sw/share/wayland-sessions/hyprland-uwsm.desktop")

    # 3. Split PAM Stack (fingerprint disabled on vm)
    rice_lock_pw = vm.succeed("cat /etc/pam.d/rice-lock-password")
    assert "pam_fprintd" not in rice_lock_pw, f"rice-lock-password must not contain pam_fprintd: {rice_lock_pw}"
    vm.fail("test -e /etc/pam.d/rice-lock-fingerprint")

    for pam_svc in ("sddm", "sddm-greeter", "login"):
      pam_txt = vm.succeed(f"cat /etc/pam.d/{pam_svc}")
      assert "pam_fprintd" not in pam_txt, f"/etc/pam.d/{pam_svc} must not contain pam_fprintd: {pam_txt}"

    # 4. Runtime Layer Seeding (writable non-store files under /home/ratul/.local/state/nixos-rice/)
    state_dir = "/home/ratul/.local/state/nixos-rice"
    state_json_path = f"{state_dir}/state.json"
    vm.succeed(f"test -f {state_json_path} && test ! -L {state_json_path} && test -w {state_json_path}")
    state_stat = vm.succeed(f"stat -c '%U:%a' {state_json_path}").strip()
    assert state_stat == "ratul:644", f"state.json must be owned by ratul with mode 644, got: {state_stat}"
    state_target = vm.succeed(f"readlink -f {state_json_path}").strip()
    assert not state_target.startswith("/nix/store/"), f"state.json must not point into /nix/store: {state_target}"

    state_data = json.loads(vm.succeed(f"cat {state_json_path}"))
    assert state_data["mode"] == "dark", f"Unexpected seeded mode: {state_data}"
    assert state_data["scheme"] == "tonal-spot", f"Unexpected seeded scheme: {state_data}"
    assert state_data["wallpaper"].endswith("/tree.png"), f"Unexpected seeded wallpaper: {state_data}"

    wp_link = f"{state_dir}/current-wallpaper"
    vm.succeed(f"test -L {wp_link} && test -r {wp_link}")
    wp_target = vm.succeed(f"readlink -f {wp_link}").strip()
    assert wp_target.endswith("/tree.png"), f"current-wallpaper must point to tree.png: {wp_target}"

    generated_targets = [
      "colors.json",
      "hyprland-colors.lua",
      "alacritty.toml",
      "kitty.conf",
      "ghostty",
      "osc-colors.sh",
      "tmux-colors.conf",
      "nixvim-colors.lua",
      "gtk3-colors.css",
      "gtk4-colors.css",
      "qt6ct-colors.conf",
      "zen-colors.css",
    ]
    for target in generated_targets:
      p = f"{state_dir}/generated/{target}"
      vm.succeed(f"test -f {p} && test ! -L {p} && test -w {p} && test -s {p}")
      p_stat = vm.succeed(f"stat -c '%U:%a' {p}").strip()
      assert p_stat == "ratul:644", f"{p} must be owned by ratul with mode 644, got: {p_stat}"
      resolved = vm.succeed(f"readlink -f {p}").strip()
      assert not resolved.startswith("/nix/store/"), f"{p} must not point into /nix/store: {resolved}"

    colors_data = json.loads(vm.succeed(f"cat {state_dir}/generated/colors.json"))
    assert colors_data["mode"] == "dark", f"Unexpected colors.json mode: {colors_data}"
    assert colors_data["scheme"] == "tonal-spot", f"Unexpected colors.json scheme: {colors_data}"
    assert not any(re.match(r"^on[A-Z]", k) for k in colors_data["colors"].keys()), (
      f"colors.json must not contain ^on[A-Z] keys: {list(colors_data['colors'].keys())}"
    )

    # 5. Systemd logind & User Session Units
    logind_raw = vm.succeed("cat /etc/systemd/logind.conf")
    logind_cp = configparser.ConfigParser(strict=False, interpolation=None)
    logind_cp.read_string(logind_raw)
    assert logind_cp.get("Login", "InhibitDelayMaxSec").strip() == "15"
    assert logind_cp.get("Login", "HandleLidSwitch").strip() == "suspend"
    assert logind_cp.get("Login", "HandleLidSwitchExternalPower").strip() == "suspend"
    assert logind_cp.get("Login", "HandleLidSwitchDocked").strip() == "ignore"
    assert logind_cp.get("Login", "HandlePowerKey").strip() == "ignore"

    user_systemd_dir = "/home/ratul/.config/systemd/user"
    vm.fail(f"test -e {user_systemd_dir}/hypridle.service")
    vm.fail(f"test -e {user_systemd_dir}/graphical-session.target.wants/hypridle.service")

    for unit in ("lock-before-sleep.service", "hyprpolkitagent.service"):
      vm.succeed(f"test -e {user_systemd_dir}/{unit}")
      vm.succeed(f"test -L {user_systemd_dir}/graphical-session.target.wants/{unit}")
      unit_txt = vm.succeed(f"cat {user_systemd_dir}/{unit}")
      assert "PartOf=graphical-session.target" in unit_txt, f"{unit} missing PartOf=graphical-session.target:\n{unit_txt}"
      assert "WantedBy=graphical-session.target" in unit_txt, f"{unit} missing WantedBy=graphical-session.target:\n{unit_txt}"
  '';
}
