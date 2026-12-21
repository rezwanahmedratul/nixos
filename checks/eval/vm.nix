{
  lib,
  pkgs,
  self,
  checkLib,
}: let
  inherit (checkLib) vmCfg physicalCfg fprintSddmCfg mkHostOverride pkgNamesOf hasPkgExactOrPrefix;

  vmToplevelDrv = builtins.unsafeDiscardStringContext vmCfg.system.build.toplevel.drvPath;
  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};

  vmAllTerminalsCfg =
    (self.nixosConfigurations.vm.extendModules {
      modules = [
        {
          nixos.terminal = {
            kitty.enable = true;
            ghostty.enable = true;
          };
        }
      ];
    }).config;
  hmAllTerminals = vmAllTerminalsCfg.home-manager.users.${vmAllTerminalsCfg.nixos.user};

  aliceCfg =
    (self.nixosConfigurations.vm.extendModules {
      modules = [
        {
          nixos = {
            user = lib.mkForce "alice";
            terminal = {
              kitty.enable = true;
              ghostty.enable = true;
            };
          };
        }
      ];
    }).config;
  hmAlice = aliceCfg.home-manager.users.alice;

  allPkgNames = pkgNamesOf (hmUser.home.packages ++ vmCfg.environment.systemPackages);
  hasPkgPrefix = prefix: hasPkgExactOrPrefix prefix allPkgNames;

  requiredPkgs = [
    "nh"
    "yazi"
    "btop"
    "bat"
    "eza"
    "fzf"
    "zoxide"
    "ripgrep"
    "lazygit"
    "git"
    "gh"
    "mpv"
    "okular"
    "nautilus"
    "qimgv"
    "file-roller"
    "gnome-calculator"
    "pavucontrol"
    "brightnessctl"
    "hyprpicker"
    "ocr-region"
    "nixos-record"
    "gpu-screen-recorder"
    "kdeconnect"
    "android-tools"
    "typst"
    "gcc"
    "clang"
    "cmake"
    "pkg-config"
    "rustc"
    "cargo"
    "python3"
  ];

  forbiddenPkgs = [
    "starship"
    "nvf"
    "wezterm"
    "waybar"
    "swaync"
    "rofi"
    "wlogout"
    "pywalfox"
  ];

  swRenderCfg =
    (mkHostOverride [
      {
        nixos.hardware.vm.softwareRender = lib.mkForce true;
      }
    ]).config;

  badRuntimeSddmSystem = mkHostOverride [
    {
      nixos.theme.sddmWallpaper = lib.mkForce "/home/ratul/.local/state/nixos-desktop/current-wallpaper";
    }
  ];

  vmChecksPass = assert lib.assertMsg (vmCfg.nixos.host == "vm") "vm host name must be vm";
  assert lib.assertMsg (vmCfg.nixos.user == "ratul") "vm user must be ratul";
  assert lib.assertMsg (vmCfg.nixos.hardware.profile == "vm") "vm hardware profile must be vm";
  assert lib.assertMsg (!vmCfg.boot.plymouth.enable) "boot.plymouth.enable must be false";
  assert lib.assertMsg vmCfg.boot.loader.systemd-boot.enable "systemd-boot must be enabled";
  assert lib.assertMsg vmCfg.services.qemuGuest.enable "qemuGuest must be enabled on vm";
  assert lib.assertMsg vmCfg.services.spice-vdagentd.enable "spice-vdagentd must be enabled on vm";
  assert lib.assertMsg (!vmCfg.services.spice-webdavd.enable) "spice-webdavd must be disabled on vm";
  assert lib.assertMsg (!vmCfg.services.smartd.enable) "smartd must be disabled on vm";
  assert lib.assertMsg vmCfg.hardware.graphics.enable "hardware.graphics.enable must be true";
  assert lib.assertMsg vmCfg.hardware.graphics.enable32Bit "hardware.graphics.enable32Bit must be true";
  assert lib.assertMsg vmCfg.hardware.enableRedistributableFirmware "hardware.enableRedistributableFirmware must be true";
  assert lib.assertMsg vmCfg.home-manager.useGlobalPkgs "home-manager.useGlobalPkgs must be true";
  assert lib.assertMsg vmCfg.home-manager.useUserPackages "home-manager.useUserPackages must be true";
  assert lib.assertMsg (hmUser.home.username == "ratul") "HM username must derive from nixos.user";
  assert lib.assertMsg (hmUser.home.homeDirectory == "/home/ratul") "HM homeDirectory must derive from nixos.user";
  assert lib.assertMsg (vmCfg.nixos.theme.mode == "dark") "nixos.theme.mode default must be dark";
  assert lib.assertMsg (vmCfg.nixos.theme.scheme == "tonal-spot") "nixos.theme.scheme default must be tonal-spot";
  assert lib.assertMsg (vmCfg.nixos.theme.sddmWallpaper == null) "nixos.theme.sddmWallpaper default must be null";
  assert lib.assertMsg (builtins.pathExists "${vmCfg.nixos.theme.wallpaper}") "nixos.theme.wallpaper must exist";
  assert lib.assertMsg (builtins.pathExists vmCfg.nixos.theme.wallpaperDir) "nixos.theme.wallpaperDir must exist";
  # Issue #18: Power backends, containers, sops-nix, AI tools, and opt-ins
  assert lib.assertMsg (vmCfg.nixos.power.backend == "none") "nixos.power.backend default on vm must be none";
  assert lib.assertMsg vmCfg.virtualisation.podman.enable "podman must be enabled";
  assert lib.assertMsg vmCfg.virtualisation.podman.dockerCompat "podman dockerCompat must be true";
  assert lib.assertMsg vmCfg.virtualisation.podman.dockerSocket.enable "podman dockerSocket must be true";
  assert lib.assertMsg vmCfg.virtualisation.podman.defaultNetwork.settings.dns_enabled "podman dns_enabled must be true";
  assert lib.assertMsg (!vmCfg.virtualisation.docker.enable) "docker must be disabled";
  assert lib.assertMsg (!vmCfg.nixos.services.omniroute.enable) "omniroute must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.cloudflareWarp.enable) "cloudflareWarp must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.shadowsocks.enable) "shadowsocks must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.nfs.enable) "nfs must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.printing.enable) "printing must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.syncthing.enable) "syncthing must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.thunar.enable) "thunar must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.flatpak.enable) "flatpak must default to false";
  assert lib.assertMsg (!vmCfg.nixos.services.steam.enable) "steam must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.libreoffice.enable) "libreoffice must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.telegram.enable) "telegram must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.localsend.enable) "localsend must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.obsStudio.enable) "obsStudio must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.vscode.enable) "vscode must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.antigravity.enable) "antigravity must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.ai.claudeCode.enable) "claudeCode must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.ai.openCode.enable) "openCode must default to false";
  assert lib.assertMsg (!vmCfg.nixos.apps.ai.geminiCli.enable) "geminiCli must default to false";
  # Issue #16: Hyprland Lua core
  assert lib.assertMsg vmCfg.programs.hyprland.enable "programs.hyprland.enable must be true";
  assert lib.assertMsg (!vmCfg.programs.hyprland.withUWSM) "programs.hyprland.withUWSM must be false";
  assert lib.assertMsg vmCfg.programs.hyprland.xwayland.enable "programs.hyprland.xwayland.enable must be true";
  assert lib.assertMsg vmCfg.xdg.portal.enable "xdg.portal.enable must be true";
  assert lib.assertMsg (builtins.any (p: lib.hasPrefix "xdg-desktop-portal-hyprland" (p.pname or p.name or "")) vmCfg.xdg.portal.extraPortals) "xdg.portal.extraPortals must include xdg-desktop-portal-hyprland";
  assert lib.assertMsg vmCfg.security.polkit.enable "security.polkit.enable must be true";
  assert lib.assertMsg hmUser.services.hyprpolkitagent.enable "HM services.hyprpolkitagent.enable must be true";
  assert lib.assertMsg (builtins.elem "graphical-session.target" hmUser.systemd.user.services.hyprpolkitagent.Unit.PartOf) "hyprpolkitagent must bind to graphical-session.target";
  assert lib.assertMsg (builtins.any (p: builtins.elem "hyprland" (p.passthru.providedSessions or [])) vmCfg.services.displayManager.sessionPackages) "sessionPackages must provide hyprland";
  assert lib.assertMsg (hmUser.wayland.windowManager.hyprland.enable && hmUser.wayland.windowManager.hyprland.configType == "lua") "HM hyprland configType must be lua";
  assert lib.assertMsg ((hmUser.xdg.configFile."hypr/hyprland.lua".onChange or "") == "") "hypr/hyprland.lua onChange must not invoke hyprctl reload";
  assert lib.assertMsg (hmUser.xdg.configFile ? "quickshell") "HM xdg.configFile.quickshell must be configured";
  assert lib.assertMsg (builtins.any (p: lib.hasPrefix "quickshell" (p.pname or p.name or "")) hmUser.home.packages) "HM home.packages must include wrapped quickshell";
  assert lib.assertMsg (builtins.any (p: lib.hasPrefix "nixos-shell" (p.pname or p.name or "")) hmUser.home.packages) "HM home.packages must include nixos-shell";
  assert lib.assertMsg (vmCfg.environment.sessionVariables.XDG_SESSION_TYPE or "" == "wayland") "XDG_SESSION_TYPE must be wayland";
  assert lib.assertMsg (vmCfg.environment.sessionVariables.XDG_CURRENT_DESKTOP or "" == "Hyprland") "XDG_CURRENT_DESKTOP must be Hyprland";
  assert lib.assertMsg (vmCfg.environment.sessionVariables.NIXOS_OZONE_WL or "" == "1") "NIXOS_OZONE_WL must be 1";
  assert lib.assertMsg (!vmCfg.nixos.hardware.vm.softwareRender) "nixos.hardware.vm.softwareRender default must be false";
  assert lib.assertMsg ((swRenderCfg.environment.sessionVariables.WLR_RENDERER_ALLOW_SOFTWARE or "") == "1") "softwareRender must set WLR_RENDERER_ALLOW_SOFTWARE=1";
  assert lib.assertMsg ((swRenderCfg.environment.sessionVariables.LIBGL_ALWAYS_SOFTWARE or "") == "1") "softwareRender must set LIBGL_ALWAYS_SOFTWARE=1";
  assert lib.assertMsg (vmCfg.nixos.hyprland.monitors == ["Virtual-1, 1920x1080@60, auto, 1"]) "vm default monitor must be Virtual-1";
  assert lib.assertMsg (!vmCfg.nixos.hyprland.blur.enable) "vm blur must be disabled by default";
  assert lib.assertMsg (!vmCfg.nixos.hyprland.shadow.enable) "vm shadow must be disabled by default";
  # Issue #17: Terminal defaults, opt-ins, and Runtime Layer wiring
  assert lib.assertMsg (vmCfg.nixos.terminal.default == "alacritty") "nixos.terminal.default must default to alacritty";
  assert lib.assertMsg hmUser.programs.alacritty.enable "alacritty must be enabled by default";
  assert lib.assertMsg (!hmUser.programs.kitty.enable) "kitty must be opt-in (false by default)";
  assert lib.assertMsg (!hmUser.programs.ghostty.enable) "ghostty must be opt-in (false by default)";
  assert lib.assertMsg (lib.any (p: lib.hasInfix "nixos-desktop/generated/alacritty.toml" p && !(lib.hasPrefix "/nix/store" p)) hmUser.programs.alacritty.settings.general.import) "alacritty must import generated/alacritty.toml from Runtime Layer";
  assert lib.assertMsg hmAllTerminals.programs.kitty.enable "opt-in kitty must enable programs.kitty";
  assert lib.assertMsg (hmAllTerminals.programs.kitty.settings.allow_remote_control == "socket-only") "kitty must set allow_remote_control = socket-only";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/kitty.conf" hmAllTerminals.programs.kitty.extraConfig) "kitty must include generated/kitty.conf";
  assert lib.assertMsg hmAllTerminals.programs.ghostty.enable "opt-in ghostty must enable programs.ghostty";
  assert lib.assertMsg (lib.any (p: lib.hasPrefix "?" p && lib.hasInfix "nixos-desktop/generated/ghostty" p) (lib.toList hmAllTerminals.programs.ghostty.settings."config-file")) "ghostty must reference optional ?.../generated/ghostty";
  assert lib.assertMsg hmUser.programs.tmux.enable "tmux must be enabled";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/tmux-colors.conf" hmUser.programs.tmux.extraConfig) "tmux must source generated/tmux-colors.conf";
  # Nixvim
  assert lib.assertMsg hmUser.programs.nixvim.enable "nixvim must be enabled";
  assert lib.assertMsg hmUser.programs.nixvim.nixpkgs.useGlobalPackages "nixvim must use global packages";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/nixvim-colors.lua" hmUser.programs.nixvim.extraConfigLua) "nixvim must load generated/nixvim-colors.lua";
  assert lib.assertMsg (lib.hasInfix "SIGUSR1" hmUser.programs.nixvim.extraConfigLua) "nixvim must handle SIGUSR1 live reload";
  assert lib.assertMsg (lib.hasInfix "pcall(dofile" hmUser.programs.nixvim.extraConfigLua) "nixvim must guard dofile with pcall";
  # Zsh + powerlevel10k
  assert lib.assertMsg hmUser.programs.zsh.enable "zsh must be enabled";
  assert lib.assertMsg hmUser.programs.zsh.oh-my-zsh.enable "oh-my-zsh must be enabled";
  assert lib.assertMsg (lib.any (p: p.name == "powerlevel10k") hmUser.programs.zsh.plugins) "powerlevel10k plugin must be configured";
  assert lib.assertMsg (lib.hasInfix "osc-colors.sh" hmUser.programs.zsh.initContent) "zsh must replay generated/osc-colors.sh";
  # Toolkits: GTK3, GTK4, Qt6
  assert lib.assertMsg hmUser.gtk.enable "gtk must be enabled";
  assert lib.assertMsg (hmUser.gtk.theme.name == "adw-gtk3-dark") "gtk theme must default to adw-gtk3-dark";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/gtk3-colors.css" hmUser.gtk.gtk3.extraCss) "gtk3 must @import generated/gtk3-colors.css";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/gtk4-colors.css" hmUser.gtk.gtk4.extraCss) "gtk4 must @import generated/gtk4-colors.css";
  assert lib.assertMsg (hmUser.dconf.settings."org/gnome/desktop/interface".color-scheme == "prefer-dark") "dconf color-scheme must default to prefer-dark";
  assert lib.assertMsg hmUser.qt.enable "qt must be enabled";
  assert lib.assertMsg (hmUser.qt.platformTheme.name == "qt6ct") "qt platformTheme must be qt6ct";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/qt6ct-colors.conf" hmUser.qt.qt6ctSettings.Appearance.color_scheme_path) "qt6ct must point to generated/qt6ct-colors.conf";
  # Browsers
  assert lib.assertMsg hmUser.programs.zen-browser.enable "zen-browser must be enabled";
  assert lib.assertMsg (hmUser.programs.zen-browser.profiles.default.settings."toolkit.legacyUserProfileCustomizations.stylesheets" == true) "zen-browser must enable legacy stylesheets";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/zen-colors.css" hmUser.programs.zen-browser.profiles.default.userChrome) "zen-browser userChrome must @import generated/zen-colors.css";
  assert lib.assertMsg (lib.hasInfix "nixos-desktop/generated/zen-colors.css" hmUser.programs.zen-browser.profiles.default.userContent) "zen-browser userContent must @import generated/zen-colors.css";
  assert lib.assertMsg hmUser.programs.chromium.enable "chromium must be enabled";
  # Required CLI & desktop packages
  assert lib.assertMsg (lib.all hasPkgPrefix requiredPkgs) "all required CLI/desktop packages must be present (missing: ${lib.concatStringsSep ", " (lib.filter (p: !(hasPkgPrefix p)) requiredPkgs)})";
  # Excluded legacy items must remain absent
  assert lib.assertMsg (!hmUser.programs.starship.enable) "starship must remain disabled";
  assert lib.assertMsg (!hmUser.programs.wezterm.enable) "wezterm must remain disabled";
  assert lib.assertMsg (!(hmUser.home.sessionVariables ? PIP_USER)) "global PIP_USER must remain absent";
  assert lib.assertMsg (!(vmCfg.environment.variables ? PIP_USER)) "system PIP_USER must remain absent";
  assert lib.assertMsg (lib.all (p: !(hasPkgPrefix p)) forbiddenPkgs) "forbidden legacy packages must remain absent (found: ${lib.concatStringsSep ", " (lib.filter hasPkgPrefix forbiddenPkgs)})";
  # Ensure no hardcoded /home/ratul leaks into Runtime Layer paths when nixos.user changes
  assert lib.assertMsg (lib.any (p: lib.hasPrefix "/home/alice/.local/state/nixos-desktop/generated/" p) hmAlice.programs.alacritty.settings.general.import) "alacritty path must derive from nixos.user";
  assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-desktop/generated/kitty.conf" hmAlice.programs.kitty.extraConfig) "kitty path must derive from nixos.user";
  assert lib.assertMsg (lib.any (p: p == "?/home/alice/.local/state/nixos-desktop/generated/ghostty") (lib.toList hmAlice.programs.ghostty.settings."config-file")) "ghostty path must derive from nixos.user";
  assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-desktop/generated/gtk3-colors.css" hmAlice.gtk.gtk3.extraCss) "gtk3 path must derive from nixos.user";
  assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-desktop/generated/qt6ct-colors.conf" hmAlice.qt.qt6ctSettings.Appearance.color_scheme_path) "qt6ct path must derive from nixos.user";
  assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-desktop/generated/zen-colors.css" hmAlice.programs.zen-browser.profiles.default.userChrome) "zen path must derive from nixos.user";
  # Issue #20: SilentSDDM Wayland login
  assert lib.assertMsg vmCfg.nixos.login.enable "vm nixos.login.enable must be true";
  assert lib.assertMsg (vmCfg.nixos.login.theme == "catppuccin-mocha") "vm nixos.login.theme must be catppuccin-mocha";
  assert lib.assertMsg (vmCfg.nixos.login.scale == 1.0) "vm nixos.login.scale must be 1.0";
  assert lib.assertMsg (vmCfg.nixos.login.blur == 0) "vm nixos.login.blur must be 0";
  assert lib.assertMsg (vmCfg.nixos.login.brightness == -0.15) "vm nixos.login.brightness must be -0.15";
  assert lib.assertMsg (!vmCfg.nixos.login.enableAnimations) "vm nixos.login.enableAnimations must be false";
  assert lib.assertMsg (vmCfg.nixos.login.profileIcons == {}) "vm nixos.login.profileIcons must be {}";
  assert lib.assertMsg (physicalCfg.nixos.login.blur == 15) "physical nixos.login.blur must be 15";
  assert lib.assertMsg (physicalCfg.nixos.login.brightness == -0.15) "physical nixos.login.brightness must be -0.15";
  assert lib.assertMsg physicalCfg.nixos.login.enableAnimations "physical nixos.login.enableAnimations must be true";
  assert lib.assertMsg (physicalCfg.nixos.login.scale == 1.0) "physical nixos.login.scale must be 1.0";
  assert lib.assertMsg vmCfg.programs.silentSDDM.enable "SilentSDDM must be enabled";
  assert lib.assertMsg vmCfg.programs.silentSDDM.wayland.enable "SilentSDDM wayland.enable must be true";
  assert lib.assertMsg (vmCfg.programs.silentSDDM.theme == "catppuccin-mocha") "SilentSDDM theme must be catppuccin-mocha";
  assert lib.assertMsg vmCfg.services.displayManager.sddm.enable "sddm must be enabled";
  assert lib.assertMsg vmCfg.services.displayManager.sddm.wayland.enable "sddm.wayland.enable must be true";
  assert lib.assertMsg (vmCfg.services.displayManager.defaultSession == "hyprland") "defaultSession must be hyprland";
  assert lib.assertMsg ((vmCfg.services.displayManager.sddm.settings.General.InputMethod or "") == "qtvirtualkeyboard") "sddm InputMethod must be qtvirtualkeyboard";
  assert lib.assertMsg (!vmCfg.security.pam.services.sddm.fprintAuth) "sddm PAM must disable fprintAuth";
  assert lib.assertMsg (!vmCfg.security.pam.services.sddm-greeter.fprintAuth) "sddm-greeter PAM must disable fprintAuth";
  assert lib.assertMsg (!fprintSddmCfg.security.pam.services.sddm.fprintAuth) "sddm PAM must disable fprintAuth even when fprintd is enabled";
  assert lib.assertMsg (!fprintSddmCfg.security.pam.services.sddm-greeter.fprintAuth) "sddm-greeter PAM must disable fprintAuth even when fprintd is enabled";
  assert lib.assertMsg (!(builtins.tryEval badRuntimeSddmSystem.config.system.build.toplevel.drvPath).success) "runtime $HOME sddmWallpaper must fail evaluation assertion";
  # Issue #23: Split PAM WlSessionLock, hypridle timers, and lock-before-sleep inhibitor (vm assertions)
  assert lib.assertMsg (!vmCfg.nixos.security.fingerprint.enable) "vm nixos.security.fingerprint.enable must default to false";
  assert lib.assertMsg (!vmCfg.services.fprintd.enable) "vm services.fprintd.enable must default to false";
  assert lib.assertMsg (!vmCfg.nixos.idle.enable) "vm nixos.idle.enable must default to false";
  assert lib.assertMsg (vmCfg.security.pam.services ? nixos-lock-password) "nixos-lock-password PAM service must be declared on vm";
  assert lib.assertMsg (!vmCfg.security.pam.services.nixos-lock-password.fprintAuth) "nixos-lock-password must disable fprintAuth";
  assert lib.assertMsg (!(vmCfg.security.pam.services ? nixos-lock-fingerprint)) "nixos-lock-fingerprint PAM service must be absent on vm";
  assert lib.assertMsg (!vmCfg.security.pam.services.login.fprintAuth) "login PAM must disable fprintAuth";
  assert lib.assertMsg (!vmCfg.security.pam.services.sudo.fprintAuth) "sudo PAM must disable fprintAuth when fingerprint is disabled";
  assert lib.assertMsg (!vmCfg.security.pam.services.polkit-1.fprintAuth) "polkit-1 PAM must disable fprintAuth when fingerprint is disabled";
  assert lib.assertMsg ((vmCfg.services.logind.settings.Login.InhibitDelayMaxSec or 0) == 15) "logind InhibitDelayMaxSec must be 15";
  assert lib.assertMsg ((vmCfg.services.logind.settings.Login.HandleLidSwitch or "") == "suspend") "logind HandleLidSwitch must be suspend";
  assert lib.assertMsg ((vmCfg.services.logind.settings.Login.HandleLidSwitchExternalPower or "") == "suspend") "logind HandleLidSwitchExternalPower must be suspend";
  assert lib.assertMsg ((vmCfg.services.logind.settings.Login.HandleLidSwitchDocked or "") == "ignore") "logind HandleLidSwitchDocked must be ignore";
  assert lib.assertMsg ((vmCfg.services.logind.settings.Login.HandlePowerKey or "") == "ignore") "logind HandlePowerKey must be ignore";
  assert lib.assertMsg (!hmUser.services.hypridle.enable) "hypridle must be disabled on vm";
  assert lib.assertMsg (hmUser.systemd.user.services ? lock-before-sleep) "lock-before-sleep user service must be present on vm";
  assert lib.assertMsg (builtins.elem "graphical-session.target" (hmUser.systemd.user.services.lock-before-sleep.Install.WantedBy or [])) "lock-before-sleep must be WantedBy graphical-session.target"; true;
in {
  eval-vm = assert vmChecksPass;
    pkgs.runCommand "eval-vm" {} ''
      printf '%s\n' ${lib.escapeShellArg vmToplevelDrv} > $out
    '';
}
