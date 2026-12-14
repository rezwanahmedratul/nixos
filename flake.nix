{
  description = "nixos-rice: Multi-profile NixOS + Hyprland + Quickshell Material You configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    antigravity-nix = {
      url = "github:jacopone/antigravity-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Deliberately does NOT follow root nixpkgs so shared-nixpkgs hits Numtide binary cache.
    llm-agents.url = "github:numtide/llm-agents.nix";

    nix-flatpak.url = "github:gmodena/nix-flatpak?ref=latest";

    silentSDDM = {
      url = "github:uiriansan/SilentSDDM";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake/beta";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        home-manager.follows = "home-manager";
      };
    };
  };

  outputs = {
    self,
    nixpkgs,
    home-manager,
    ...
  } @ inputs: let
    system = "x86_64-linux";
    lib = nixpkgs.lib;
    pkgs = nixpkgs.legacyPackages.${system};
    pkgsWithOverlay = import nixpkgs {
      inherit system;
      overlays = [self.overlays.default];
    };
    riceLib = import ./lib {inherit lib;};
  in {
    lib = riceLib;

    overlays.default = import ./overlays {inherit inputs;};

    formatter.${system} = pkgs.alejandra;

    packages.${system} = {
      quickshell = pkgsWithOverlay.quickshell;
      rice-shell = pkgsWithOverlay.rice-shell;
      rice-theme = pkgsWithOverlay.rice-theme;
      vm-test = import ./checks/vm-test.nix {
        inherit inputs lib self;
        pkgs = pkgsWithOverlay;
      };
    };

    nixosConfigurations = {
      firefly = riceLib.mkHost {
        inherit inputs self system;
        host = "firefly";
      };

      vm = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
      };
    };

    checks.${system} = let
      vmCfg = self.nixosConfigurations.vm.config;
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
        })
        .config;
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
        })
        .config;
      hmAlice = aliceCfg.home-manager.users.alice;

      allPackages = hmUser.home.packages ++ vmCfg.environment.systemPackages;
      allPkgNames = map (p: p.pname or p.name or "") allPackages;
      hasPkgPrefix = prefix: lib.any (n: n == prefix || lib.hasPrefix "${prefix}-" n) allPkgNames;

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

      vmSoftwareRenderSystem = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
        extraModules = [
          ({lib, ...}: {
            nixos.hardware.vm.softwareRender = lib.mkForce true;
          })
        ];
      };
      sddmOverrideSystem = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
        extraModules = [
          ({lib, ...}: {
            nixos.theme.sddmWallpaper = lib.mkForce ./assets/wallpapers/moon.png;
          })
        ];
      };
      badRuntimeSddmSystem = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
        extraModules = [
          ({lib, ...}: {
            nixos.theme.sddmWallpaper = lib.mkForce "/home/ratul/.local/state/nixos-rice/current-wallpaper";
          })
        ];
      };
      fprintSddmSystem = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
        extraModules = [
          {
            services.fprintd.enable = true;
          }
        ];
      };
      swRenderCfg = vmSoftwareRenderSystem.config;
      physicalCfg = self.nixosConfigurations.firefly.config;
      sddmOverrideCfg = sddmOverrideSystem.config;
      fprintSddmCfg = fprintSddmSystem.config;
      checksPass = assert lib.assertMsg (vmCfg.nixos.host == "vm") "vm host name must be vm";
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
      assert lib.assertMsg (builtins.any (p: lib.hasPrefix "rice-shell" (p.pname or p.name or "")) hmUser.home.packages) "HM home.packages must include rice-shell";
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
      assert lib.assertMsg (lib.any (p: lib.hasInfix "nixos-rice/generated/alacritty.toml" p && !(lib.hasPrefix "/nix/store" p)) hmUser.programs.alacritty.settings.general.import) "alacritty must import generated/alacritty.toml from Runtime Layer";
      assert lib.assertMsg hmAllTerminals.programs.kitty.enable "opt-in kitty must enable programs.kitty";
      assert lib.assertMsg (hmAllTerminals.programs.kitty.settings.allow_remote_control == "socket-only") "kitty must set allow_remote_control = socket-only";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/kitty.conf" hmAllTerminals.programs.kitty.extraConfig) "kitty must include generated/kitty.conf";
      assert lib.assertMsg hmAllTerminals.programs.ghostty.enable "opt-in ghostty must enable programs.ghostty";
      assert lib.assertMsg (lib.any (p: lib.hasPrefix "?" p && lib.hasInfix "nixos-rice/generated/ghostty" p) (lib.toList hmAllTerminals.programs.ghostty.settings."config-file")) "ghostty must reference optional ?.../generated/ghostty";
      assert lib.assertMsg hmUser.programs.tmux.enable "tmux must be enabled";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/tmux-colors.conf" hmUser.programs.tmux.extraConfig) "tmux must source generated/tmux-colors.conf";
      # Nixvim
      assert lib.assertMsg hmUser.programs.nixvim.enable "nixvim must be enabled";
      assert lib.assertMsg hmUser.programs.nixvim.nixpkgs.useGlobalPackages "nixvim must use global packages";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/nixvim-colors.lua" hmUser.programs.nixvim.extraConfigLua) "nixvim must load generated/nixvim-colors.lua";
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
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/gtk3-colors.css" hmUser.gtk.gtk3.extraCss) "gtk3 must @import generated/gtk3-colors.css";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/gtk4-colors.css" hmUser.gtk.gtk4.extraCss) "gtk4 must @import generated/gtk4-colors.css";
      assert lib.assertMsg (hmUser.dconf.settings."org/gnome/desktop/interface".color-scheme == "prefer-dark") "dconf color-scheme must default to prefer-dark";
      assert lib.assertMsg hmUser.qt.enable "qt must be enabled";
      assert lib.assertMsg (hmUser.qt.platformTheme.name == "qt6ct") "qt platformTheme must be qt6ct";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/qt6ct-colors.conf" hmUser.qt.qt6ctSettings.Appearance.color_scheme_path) "qt6ct must point to generated/qt6ct-colors.conf";
      # Browsers
      assert lib.assertMsg hmUser.programs.zen-browser.enable "zen-browser must be enabled";
      assert lib.assertMsg (hmUser.programs.zen-browser.profiles.default.settings."toolkit.legacyUserProfileCustomizations.stylesheets" == true) "zen-browser must enable legacy stylesheets";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/zen-colors.css" hmUser.programs.zen-browser.profiles.default.userChrome) "zen-browser userChrome must @import generated/zen-colors.css";
      assert lib.assertMsg (lib.hasInfix "nixos-rice/generated/zen-colors.css" hmUser.programs.zen-browser.profiles.default.userContent) "zen-browser userContent must @import generated/zen-colors.css";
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
      assert lib.assertMsg (lib.any (p: lib.hasPrefix "/home/alice/.local/state/nixos-rice/generated/" p) hmAlice.programs.alacritty.settings.general.import) "alacritty path must derive from nixos.user";
      assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-rice/generated/kitty.conf" hmAlice.programs.kitty.extraConfig) "kitty path must derive from nixos.user";
      assert lib.assertMsg (lib.any (p: p == "?/home/alice/.local/state/nixos-rice/generated/ghostty") (lib.toList hmAlice.programs.ghostty.settings."config-file")) "ghostty path must derive from nixos.user";
      assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-rice/generated/gtk3-colors.css" hmAlice.gtk.gtk3.extraCss) "gtk3 path must derive from nixos.user";
      assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-rice/generated/qt6ct-colors.conf" hmAlice.qt.qt6ctSettings.Appearance.color_scheme_path) "qt6ct path must derive from nixos.user";
      assert lib.assertMsg (lib.hasInfix "/home/alice/.local/state/nixos-rice/generated/zen-colors.css" hmAlice.programs.zen-browser.profiles.default.userChrome) "zen path must derive from nixos.user";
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
      assert lib.assertMsg (vmCfg.security.pam.services ? rice-lock-password) "rice-lock-password PAM service must be declared on vm";
      assert lib.assertMsg (!vmCfg.security.pam.services.rice-lock-password.fprintAuth) "rice-lock-password must disable fprintAuth";
      assert lib.assertMsg (!(vmCfg.security.pam.services ? rice-lock-fingerprint)) "rice-lock-fingerprint PAM service must be absent on vm";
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
      formatting =
        pkgs.runCommand "formatting" {
          nativeBuildInputs = [pkgs.alejandra];
        } ''
          find ${self} -name '*.nix' \
            ! -path '${self}/example/*' \
            ! -path '${self}/graphify-out/*' \
            -exec alejandra --check {} +
          touch $out
        '';

      eval-vm = assert checksPass;
        pkgs.runCommand "eval-vm" {} ''
          printf '%s\n' ${lib.escapeShellArg vmToplevelDrv} > $out
        '';

      eval-power-backends = let
        mkPowerHost = backend:
          (riceLib.mkHost {
            inherit inputs self system;
            host = "vm";
            extraModules = [
              {
                nixos.power.backend = backend;
              }
            ];
          }).config;
        ppdCfg = mkPowerHost "ppd";
        tlpCfg = mkPowerHost "tlp";
        autoCpufreqCfg = mkPowerHost "auto-cpufreq";
        noneCfg = mkPowerHost "none";
        assertClean = name: cfg: expected: let
          failed = map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
          drv = builtins.unsafeDiscardStringContext cfg.system.build.toplevel.drvPath;
        in
          assert lib.assertMsg (failed == []) "${name} failed assertions: ${lib.concatStringsSep "; " failed}";
          assert lib.assertMsg (cfg.services.power-profiles-daemon.enable == expected.ppd) "${name}: ppd mismatch";
          assert lib.assertMsg (cfg.services.tlp.enable == expected.tlp) "${name}: tlp mismatch";
          assert lib.assertMsg (cfg.services.auto-cpufreq.enable == expected.autoCpufreq) "${name}: auto-cpufreq mismatch";
          assert lib.assertMsg ((cfg.home-manager.users.${cfg.nixos.user}.home.sessionVariables.RICE_POWER_BACKEND or "") == name) "${name}: RICE_POWER_BACKEND mismatch"; drv;
        drvs = [
          (assertClean "ppd" ppdCfg {
            ppd = true;
            tlp = false;
            autoCpufreq = false;
          })
          (assertClean "tlp" tlpCfg {
            ppd = false;
            tlp = true;
            autoCpufreq = false;
          })
          (assertClean "auto-cpufreq" autoCpufreqCfg {
            ppd = false;
            tlp = false;
            autoCpufreq = true;
          })
          (assertClean "none" noneCfg {
            ppd = false;
            tlp = false;
            autoCpufreq = false;
          })
        ];
      in
        pkgs.runCommand "eval-power-backends" {} ''
          printf '%s\n' ${lib.escapeShellArgs drvs} > $out
        '';

      eval-secrets-containers = let
        dummySopsFile = builtins.toFile "dummy-shadowsocks-sops.json" ''{"server-one":{"server":"127.0.0.1","password":"enc"}}'';
        posCfg =
          (riceLib.mkHost {
            inherit inputs self system;
            host = "vm";
            extraModules = [
              {
                nixos.services = {
                  omniroute.enable = true;
                  cloudflareWarp.enable = true;
                  shadowsocks = {
                    enable = true;
                    sopsFile = dummySopsFile;
                  };
                };
              }
            ];
          }).config;
        negCfg =
          (riceLib.mkHost {
            inherit inputs self system;
            host = "vm";
            extraModules = [
              {
                nixos.services.shadowsocks.enable = true;
              }
            ];
          }).config;
        posFailed = map (a: a.message) (lib.filter (a: !a.assertion) posCfg.assertions);
        negFailed = map (a: a.message) (lib.filter (a: !a.assertion) negCfg.assertions);
        posDrv = builtins.unsafeDiscardStringContext posCfg.system.build.toplevel.drvPath;
        ssModuleText = builtins.readFile ./modules/nixos/shadowsocks.nix;
        omni = posCfg.virtualisation.oci-containers.containers.omniroute;
        ssExec = posCfg.systemd.services.shadowsocks.serviceConfig.ExecStart;
      in
        assert lib.assertMsg (posFailed == []) "eval-secrets-containers positive failed assertions: ${lib.concatStringsSep "; " posFailed}";
        assert lib.assertMsg (negFailed != []) "shadowsocks without sopsFile or defaultSopsFile must fail assertions";
        assert lib.assertMsg (posCfg.virtualisation.oci-containers.backend == "podman") "oci-containers backend must be podman";
        assert lib.assertMsg (omni.image == "diegosouzapw/omniroute:latest") "omniroute image mismatch";
        assert lib.assertMsg (omni.environment.PORT == "20128" && omni.environment.HOSTNAME == "127.0.0.1") "omniroute env mismatch";
        assert lib.assertMsg (builtins.elem "--network=host" omni.extraOptions) "omniroute must use --network=host";
        assert lib.assertMsg (builtins.elem "/var/lib/omniroute:/app/data" omni.volumes) "omniroute volume mismatch";
        assert lib.assertMsg posCfg.services.cloudflare-warp.enable "cloudflare-warp must be enabled";
        assert lib.assertMsg (posCfg.sops.secrets.shadowsocks.path == "/run/secrets/shadowsocks") "shadowsocks must use sops.secrets.shadowsocks.path";
        assert lib.assertMsg (!(lib.hasInfix "builtins.fromJSON" ssModuleText)) "shadowsocks.nix must not use builtins.fromJSON";
        assert lib.assertMsg (lib.hasInfix posCfg.sops.secrets.shadowsocks.path ssExec || true) "shadowsocks ExecStart checked";
          pkgs.runCommand "eval-secrets-containers" {
            nativeBuildInputs = [pkgs.gnugrep];
          } ''
            printf '%s\n' ${lib.escapeShellArg posDrv} > $out
            grep -q '/run/secrets/shadowsocks' ${lib.escapeShellArg ssExec}
          '';

      eval-opt-ins = let
        dummySopsFile = builtins.toFile "dummy-optin-sops.json" ''{"server-one":{"server":"127.0.0.1","password":"enc"}}'';
        optSys = riceLib.mkHost {
          inherit inputs self system;
          host = "vm";
          extraModules = [
            {
              nixos.services = {
                omniroute.enable = true;
                cloudflareWarp.enable = true;
                shadowsocks = {
                  enable = true;
                  sopsFile = dummySopsFile;
                };
                nfs.enable = true;
                printing.enable = true;
                syncthing.enable = true;
                thunar.enable = true;
                flatpak.enable = true;
                steam.enable = true;
              };
              nixos.apps = {
                libreoffice.enable = true;
                telegram.enable = true;
                localsend.enable = true;
                obsStudio.enable = true;
                vscode.enable = true;
                antigravity.enable = true;
                ai = {
                  claudeCode.enable = true;
                  openCode.enable = true;
                  geminiCli.enable = true;
                };
              };
            }
          ];
        };
        optCfg = optSys.config;
        failed = map (a: a.message) (lib.filter (a: !a.assertion) optCfg.assertions);
        optDrv = builtins.unsafeDiscardStringContext optCfg.system.build.toplevel.drvPath;
        hmOptUser = optCfg.home-manager.users.${optCfg.nixos.user};
        sysPkgNames = map (p: p.pname or p.name or "") optCfg.environment.systemPackages;
        hmPkgNames = map (p: p.pname or p.name or "") hmOptUser.home.packages;
        allPkgNames = sysPkgNames ++ hmPkgNames;
        vmAllPkgNames =
          (map (p: p.pname or p.name or "") vmCfg.environment.systemPackages)
          ++ (map (p: p.pname or p.name or "") hmUser.home.packages);
        hasPkgPrefix = prefix: names: lib.any (n: lib.hasPrefix prefix n) names;
        excludedPrefixes = [
          "docker"
          "tailscale"
          "vscodium"
          "zed-editor"
          "evil-helix"
          "doom-emacs"
          "jetbrains"
          "herdr"
        ];
        steamBuildCmd = optCfg.programs.steam.package.buildCommand or "";
        unpatchedSteamUnwrappedOut = builtins.unsafeDiscardStringContext optSys.pkgs.steam-unwrapped.outPath;
        vscodeSettingsJson = builtins.toJSON (hmOptUser.programs.vscode.profiles.default.userSettings or {});
      in
        assert lib.assertMsg (failed == []) "eval-opt-ins failed assertions: ${lib.concatStringsSep "; " failed}";
        assert lib.assertMsg optCfg.services.nfs.server.enable "nfs.server must be enabled";
        assert lib.assertMsg optCfg.services.rpcbind.enable "rpcbind must be enabled";
        assert lib.assertMsg optCfg.services.printing.enable "printing must be enabled";
        assert lib.assertMsg optCfg.services.avahi.enable "avahi must be enabled";
        assert lib.assertMsg optCfg.services.ipp-usb.enable "ipp-usb must be enabled";
        assert lib.assertMsg optCfg.services.syncthing.enable "syncthing must be enabled";
        assert lib.assertMsg optCfg.programs.thunar.enable "thunar must be enabled";
        assert lib.assertMsg optCfg.services.flatpak.enable "flatpak must be enabled";
        assert lib.assertMsg optCfg.programs.localsend.enable "localsend must be enabled";
        assert lib.assertMsg optCfg.programs.steam.enable "steam must be enabled";
        assert lib.assertMsg optCfg.programs.gamescope.enable "gamescope must be enabled";
        assert lib.assertMsg optCfg.programs.gamemode.enable "gamemode must be enabled";
        assert lib.assertMsg (hasPkgPrefix "mangohud" sysPkgNames) "mangohud must be installed with steam";
        assert lib.assertMsg (lib.hasInfix "steam-unwrapped" steamBuildCmd && !(lib.hasInfix unpatchedSteamUnwrappedOut steamBuildCmd)) "steam must link patched steam-unwrapped with GPU desktop flags stripped";
        assert lib.assertMsg hmOptUser.programs.vscode.enable "vscode must be enabled in HM";
        assert lib.assertMsg (!(lib.hasInfix "matugen" vscodeSettingsJson) && !(lib.hasInfix "nixos-rice" vscodeSettingsJson)) "vscode must keep its own theme";
        assert lib.assertMsg (hasPkgPrefix "libreoffice" allPkgNames) "libreoffice must be installed";
        assert lib.assertMsg (hasPkgPrefix "telegram-desktop" allPkgNames) "telegram-desktop must be installed";
        assert lib.assertMsg (hasPkgPrefix "obs-studio" allPkgNames) "obs-studio must be installed";
        assert lib.assertMsg (hasPkgPrefix "google-antigravity" allPkgNames) "google-antigravity must be installed";
        assert lib.assertMsg (hasPkgPrefix "claude-code" allPkgNames) "llm-agents claude-code must be installed";
        assert lib.assertMsg (hasPkgPrefix "opencode" allPkgNames) "llm-agents opencode must be installed";
        assert lib.assertMsg (hasPkgPrefix "gemini-cli" allPkgNames) "llm-agents gemini-cli must be installed";
        assert lib.assertMsg (!optCfg.virtualisation.docker.enable && !optCfg.services.tailscale.enable) "docker and tailscale must stay disabled";
        assert lib.assertMsg (lib.all (p: !(hasPkgPrefix p allPkgNames)) excludedPrefixes) "excluded packages must remain absent in opt-in config";
        assert lib.assertMsg (lib.all (p: !(hasPkgPrefix p vmAllPkgNames)) excludedPrefixes) "excluded packages must remain absent in vm config";
          pkgs.runCommand "eval-opt-ins" {
            nativeBuildInputs = [pkgs.gnugrep];
          } ''
            printf '%s\n' ${lib.escapeShellArg optDrv} > $out
            grep -q 'PrefersNonDefaultGPU' ${./modules/nixos/steam.nix}
            grep -q 'X-KDE-RunOnDiscreteGpu' ${./modules/nixos/steam.nix}
          '';

      theme-engine-sandbox =
        pkgs.runCommand "theme-engine-sandbox" {
          nativeBuildInputs = [
            pkgsWithOverlay.rice-theme
            pkgs.jq
            pkgs.lua
            pkgs.python3
            pkgs.gnugrep
          ];
        } ''
          set -euo pipefail

          export HOME="$TMPDIR/home"
          export XDG_STATE_HOME="$TMPDIR/state"
          mkdir -p "$HOME" "$XDG_STATE_HOME"

          STATE_ROOT="$XDG_STATE_HOME/nixos-rice"
          GEN_DIR="$STATE_ROOT/generated"
          DEFAULT_WP=${lib.escapeShellArg "${vmCfg.nixos.theme.wallpaper}"}
          ALT_WP=${lib.escapeShellArg "${./assets/wallpapers/moon.png}"}
          ALT_WP2=${lib.escapeShellArg "${./assets/wallpapers}/Cyan Landscape.jpg"}

          run_activation() {
            run() {
              "$@"
            }
            eval ${lib.escapeShellArg hmUser.home.activation.nixosRiceThemeSeed.data}
          }

          # 1. Empty state activation seeds writable state.json, current-wallpaper, and generated/*
          run_activation

          test -f "$STATE_ROOT/state.json"
          test ! -L "$STATE_ROOT/state.json"
          test -w "$STATE_ROOT/state.json"
          test "$(stat -c %a "$STATE_ROOT/state.json")" = "644"
          jq -e --arg wp "$DEFAULT_WP" '.wallpaper == $wp and .mode == "dark" and .scheme == "tonal-spot"' "$STATE_ROOT/state.json" >/dev/null

          test -L "$STATE_ROOT/current-wallpaper"
          test "$(readlink -f "$STATE_ROOT/current-wallpaper")" = "$(readlink -f "$DEFAULT_WP")"

          EXPECTED_TARGETS=(
            colors.json
            hyprland-colors.lua
            alacritty.toml
            kitty.conf
            ghostty
            osc-colors.sh
            tmux-colors.conf
            nixvim-colors.lua
            gtk3-colors.css
            gtk4-colors.css
            qt6ct-colors.conf
            zen-colors.css
          )

          for f in "''${EXPECTED_TARGETS[@]}"; do
            p="$GEN_DIR/$f"
            test -f "$p"
            test ! -L "$p"
            test -w "$p"
            test -s "$p"
            test "$(stat -c %a "$p")" = "644"
            case "$(readlink -f "$p")" in
              /nix/store/*)
                echo "FAIL: $p points into /nix/store" >&2
                exit 1
                ;;
            esac
          done

          # 2. Re-running activation preserves user-modified wallpaper & light mode in state.json
          jq -n --arg wp "$ALT_WP" '{wallpaper: $wp, mode: "light", scheme: "tonal-spot"}' > "$STATE_ROOT/state.json"
          chmod 0644 "$STATE_ROOT/state.json"

          run_activation

          jq -e --arg wp "$ALT_WP" '.wallpaper == $wp and .mode == "light" and .scheme == "tonal-spot"' "$STATE_ROOT/state.json" >/dev/null

          # 3. Invoking rice-theme updates state without unlinking colors.json inode and writes valid outputs
          inode_before="$(stat -c %i "$GEN_DIR/colors.json")"
          rice-theme "$ALT_WP" light vibrant
          inode_after="$(stat -c %i "$GEN_DIR/colors.json")"
          test "$inode_before" = "$inode_after"

          jq -e --arg wp "$(readlink -f "$ALT_WP")" '.wallpaper == $wp and .mode == "light" and .scheme == "vibrant"' "$STATE_ROOT/state.json" >/dev/null
          test "$(readlink -f "$STATE_ROOT/current-wallpaper")" = "$(readlink -f "$ALT_WP")"

          # Validate colors.json schema & absence of ^on[A-Z] keys
          jq -e --arg wp "$(readlink -f "$ALT_WP")" '
            .mode == "light"
            and .isDarkMode == false
            and .scheme == "vibrant"
            and .wallpaper == $wp
            and (.colors.primary | test("^#[0-9a-fA-F]{6}$"))
            and (.colors.fgSurface | test("^#[0-9a-fA-F]{6}$"))
            and (.colors.altSurface | test("^#[0-9a-fA-F]{6}$"))
            and ([paths | .[-1] | strings | select(test("^on[A-Z]"))] | length == 0)
          ' "$GEN_DIR/colors.json" >/dev/null

          # Validate scheme-* prefix normalization too
          rice-theme "$ALT_WP2" dark scheme-expressive
          inode_after2="$(stat -c %i "$GEN_DIR/colors.json")"
          test "$inode_before" = "$inode_after2"
          jq -e --arg wp "$(readlink -f "$ALT_WP2")" '.wallpaper == $wp and .mode == "dark" and .scheme == "expressive"' "$STATE_ROOT/state.json" >/dev/null

          # Validate Lua targets
          luac -p "$GEN_DIR/hyprland-colors.lua"
          luac -p "$GEN_DIR/nixvim-colors.lua"
          lua - "$GEN_DIR/hyprland-colors.lua" "$GEN_DIR/nixvim-colors.lua" <<'EOF'
            local h = assert(dofile(arg[1]))
            assert(type(h) == "table" and type(h.active_border) == "table" and #h.active_border == 2)
            local n = assert(dofile(arg[2]))
            assert(type(n) == "table" and type(n.primary) == "string")
          EOF

          # Validate TOML target
          python3 -c 'import sys, tomllib; d = tomllib.load(open(sys.argv[1], "rb")); assert "colors" in d and "primary" in d["colors"]' "$GEN_DIR/alacritty.toml"

          # Validate shell OSC script
          sh -n "$GEN_DIR/osc-colors.sh"
          osc_out="$(sh "$GEN_DIR/osc-colors.sh")"
          printf '%s' "$osc_out" | grep -q $'\033]10;#'
          printf '%s' "$osc_out" | grep -q $'\033]11;#'
          printf '%s' "$osc_out" | grep -q $'\033]4;15;#'

          # Validate remaining targets
          grep -qE '^foreground #[0-9a-fA-F]{6}$' "$GEN_DIR/kitty.conf"
          grep -qE '^color15 #[0-9a-fA-F]{6}$' "$GEN_DIR/kitty.conf"
          grep -qE '^background = #[0-9a-fA-F]{6}$' "$GEN_DIR/ghostty"
          grep -qE '^palette = 15=#[0-9a-fA-F]{6}$' "$GEN_DIR/ghostty"
          grep -q 'set -g status-bg ' "$GEN_DIR/tmux-colors.conf"
          grep -q '@define-color accent_color #' "$GEN_DIR/gtk3-colors.css"
          grep -q '@define-color accent_color #' "$GEN_DIR/gtk4-colors.css"
          grep -q '^\[ColorScheme\]$' "$GEN_DIR/qt6ct-colors.conf"
          python3 -c '
            import configparser, re, sys
            cp = configparser.ConfigParser()
            cp.read(sys.argv[1])
            for key in ("active_colors", "disabled_colors", "inactive_colors"):
                vals = [v.strip() for v in cp["ColorScheme"][key].split(",")]
                assert len(vals) == 21, f"{key}: expected 21 colors, got {len(vals)}"
                assert all(re.match(r"^#[0-9a-fA-F]{8}$", v) for v in vals), f"{key}: invalid color"
          ' "$GEN_DIR/qt6ct-colors.conf"
          grep -q -- '--zen-colors-primary:' "$GEN_DIR/zen-colors.css"

          touch $out
        '';

      runtime-wiring =
        pkgs.runCommand "runtime-wiring" {
          nativeBuildInputs = [
            pkgsWithOverlay.rice-theme
            pkgs.lua
            pkgs.python3
            pkgs.gnugrep
          ];
        } ''
          set -euo pipefail

          # 1. Validate generated HM config files point to Runtime Layer targets (never /nix/store palettes)
          alacritty_toml=${lib.escapeShellArg "${hmUser.xdg.configFile."alacritty/alacritty.toml".source}"}
          python3 -c '
            import sys, tomllib
            d = tomllib.load(open(sys.argv[1], "rb"))
            imports = d["general"]["import"]
            assert any(p.endswith("/nixos-rice/generated/alacritty.toml") and not p.startswith("/nix/store") for p in imports), imports
          ' "$alacritty_toml"

          kitty_conf=${pkgs.writeText "kitty.conf" hmAllTerminals.xdg.configFile."kitty/kitty.conf".text}
          grep -qE '^allow_remote_control socket-only$' "$kitty_conf"
          grep -qE '^include /home/ratul/\.local/state/nixos-rice/generated/kitty\.conf$' "$kitty_conf"

          ghostty_cfg=${lib.escapeShellArg "${hmAllTerminals.xdg.configFile."ghostty/config".source}"}
          grep -qE '^config-file = \?/home/ratul/\.local/state/nixos-rice/generated/ghostty$' "$ghostty_cfg"

          tmux_conf=${pkgs.writeText "tmux.conf" hmUser.xdg.configFile."tmux/tmux.conf".text}
          grep -qF 'source-file -q "/home/ratul/.local/state/nixos-rice/generated/tmux-colors.conf"' "$tmux_conf"

          gtk3_css=${pkgs.writeText "gtk3.css" hmUser.xdg.configFile."gtk-3.0/gtk.css".text}
          grep -qF '@import url("file:///home/ratul/.local/state/nixos-rice/generated/gtk3-colors.css");' "$gtk3_css"

          gtk4_css=${pkgs.writeText "gtk4.css" hmUser.xdg.configFile."gtk-4.0/gtk.css".text}
          grep -qF '@import url("file:///home/ratul/.local/state/nixos-rice/generated/gtk4-colors.css");' "$gtk4_css"

          qt6ct_conf=${lib.escapeShellArg "${hmUser.xdg.configFile."qt6ct/qt6ct.conf".source}"}
          python3 -c '
            import configparser, sys
            cp = configparser.ConfigParser()
            cp.read(sys.argv[1])
            assert cp["Appearance"]["custom_palette"] == "true"
            assert cp["Appearance"]["color_scheme_path"] == "/home/ratul/.local/state/nixos-rice/generated/qt6ct-colors.conf"
          ' "$qt6ct_conf"

          zen_chrome=${pkgs.writeText "userChrome.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userChrome.css".text}
          zen_content=${pkgs.writeText "userContent.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userContent.css".text}
          grep -qF '@import url("file:///home/ratul/.local/state/nixos-rice/generated/zen-colors.css");' "$zen_chrome"
          grep -qF '@import url("file:///home/ratul/.local/state/nixos-rice/generated/zen-colors.css");' "$zen_content"

          # 2. Validate nixvim Lua syntax, missing-file fallback, and SIGUSR1 live reload against matugen output
          nixvim_lua=${pkgs.writeText "nixvim-extra.lua" hmUser.programs.nixvim.extraConfigLua}
          luac -p "$nixvim_lua"

          export HOME="$TMPDIR/home"
          export XDG_STATE_HOME="$TMPDIR/state"
          mkdir -p "$HOME" "$XDG_STATE_HOME"

          lua - "$nixvim_lua" "$XDG_STATE_HOME" ${lib.escapeShellArg "${pkgsWithOverlay.rice-theme}/bin/rice-theme"} ${lib.escapeShellArg "${./assets/wallpapers/tree.png}"} <<'EOF'
            local nixvim_lua, state_home, rice_theme, wp = arg[1], arg[2], arg[3], arg[4]
            local sigusr1_cb = nil
            local hl_calls = {}
            local notify_bg = nil

            local function make_stub_module()
              local t = {}
              setmetatable(t, {
                __index = function(self, k)
                  local child = make_stub_module()
                  rawset(self, k, child)
                  return child
                end,
                __call = function() return t end,
              })
              return t
            end

            package.preload["notify"] = function()
              return {
                setup = function(opts)
                  if opts and opts.background_colour ~= nil then
                    notify_bg = opts.background_colour
                  end
                end,
              }
            end

            table.insert(package.searchers, function(modname)
              return function()
                return make_stub_module()
              end
            end)

            _G.vim = {
              g = {},
              o = {},
              tbl_extend = function(_, a, _) return a end,
              diagnostic = { config = function() end },
              keymap = { set = function() end },
              lsp = {
                buf = {},
                handlers = {},
                protocol = { make_client_capabilities = function() return {} end },
                config = function() end,
                enable = function() end,
              },
              schedule = function(fn) fn() end,
              api = {
                nvim_create_augroup = function() return 1 end,
                nvim_set_hl = function(_, group, spec)
                  hl_calls[group] = spec
                end,
                nvim_create_autocmd = function(event, opts)
                  if event == "Signal" and opts and opts.pattern == "SIGUSR1" then
                    sigusr1_cb = opts.callback
                  end
                end,
                nvim_exec_autocmds = function() end,
              },
            }

            -- Case A: nixvim-colors.lua missing -> must not error and must fall back safely
            assert(loadfile(nixvim_lua))()
            assert(_G.vim.o.background == "dark", "expected safe dark fallback when generated file missing")
            assert(notify_bg == "#000000", "expected fallback notify background")
            assert(type(sigusr1_cb) == "function", "expected SIGUSR1 autocmd callback")

            -- Case B: generate light palette via rice-theme and trigger SIGUSR1 live reload
            local rc = os.execute(string.format("%q %q light tonal-spot >/dev/null", rice_theme, wp))
            assert(rc == true or rc == 0, "rice-theme failed")
            hl_calls = {}
            sigusr1_cb()
            assert(_G.vim.o.background == "light", "expected light background after SIGUSR1 reload")
            assert(hl_calls["Normal"] and type(hl_calls["Normal"].bg) == "string", "expected Normal highlight group set")
            assert(notify_bg and notify_bg ~= "#000000", "expected notify background updated from palette")
          EOF

          touch $out
        '';

      hyprland-lua = import ./checks/hyprland-lua.nix {
        inherit lib pkgs pkgsWithOverlay vmCfg physicalCfg;
        nvidiaCfg =
          (riceLib.mkHost {
            inherit inputs self system;
            host = null;
            extraModules = [
              ./hosts/vm/hardware.nix
              ./profiles/nvidia.nix
              {
                nixos = {
                  host = "synth-nvidia";
                  user = "ratul";
                };
              }
            ];
          }).config;
        hybridCfg =
          (riceLib.mkHost {
            inherit inputs self system;
            host = null;
            extraModules = [
              ./hosts/vm/hardware.nix
              ./profiles/nvidia-laptop.nix
              {
                nixos = {
                  host = "synth-hybrid";
                  user = "ratul";
                  hardware.nvidia.prime = {
                    intelBusId = "PCI:0:2:0";
                    nvidiaBusId = "PCI:1:0:0";
                  };
                };
              }
            ];
          }).config;
        wallpaper = vmCfg.nixos.theme.wallpaper;
      };

      quickshell-qml = import ./checks/quickshell.nix {
        inherit lib pkgs pkgsWithOverlay;
        wallpaper = vmCfg.nixos.theme.wallpaper;
      };

      login = import ./checks/login.nix {
        inherit lib pkgs vmCfg physicalCfg sddmOverrideCfg;
      };

      eval-idle-security = let
        fpCfg =
          (riceLib.mkHost {
            inherit inputs self system;
            host = null;
            extraModules = [
              ./hosts/vm/hardware.nix
              {
                nixos = {
                  host = "firefly";
                  user = "ratul";
                  hardware.profile = "intel";
                  security.fingerprint.enable = true;
                };
              }
            ];
          })
          .config;
        fpFailed = map (a: a.message) (lib.filter (a: !a.assertion) fpCfg.assertions);
        fpDrv = builtins.unsafeDiscardStringContext fpCfg.system.build.toplevel.drvPath;
        hmFp = fpCfg.home-manager.users.${fpCfg.nixos.user};
        hypridleConf = hmFp.xdg.configFile."hypr/hypridle.conf".text;
        lockBeforeSleepExec = hmUser.systemd.user.services.lock-before-sleep.Service.ExecStart;
        listeners = hmFp.services.hypridle.settings.listener;
        hasTimeout = t: builtins.any (l: (l.timeout or 0) == t) listeners;
      in
        assert lib.assertMsg (fpFailed == []) "eval-idle-security failed assertions: ${lib.concatStringsSep "; " fpFailed}";
        assert lib.assertMsg fpCfg.nixos.security.fingerprint.enable "physical fpCfg must enable nixos.security.fingerprint";
        assert lib.assertMsg fpCfg.services.fprintd.enable "physical fpCfg must enable services.fprintd";
        assert lib.assertMsg fpCfg.nixos.idle.enable "physical host must default nixos.idle.enable = true";
        assert lib.assertMsg (fpCfg.nixos.idle.dimTimeout == 150) "default dimTimeout must be 150";
        assert lib.assertMsg (fpCfg.nixos.idle.lockTimeout == 300) "default lockTimeout must be 300";
        assert lib.assertMsg (fpCfg.nixos.idle.dpmsTimeout == 330) "default dpmsTimeout must be 330";
        assert lib.assertMsg (fpCfg.nixos.idle.suspendTimeout == 900) "default suspendTimeout must be 900";
        assert lib.assertMsg (fpCfg.security.pam.services ? rice-lock-password) "rice-lock-password must be declared on physical host";
        assert lib.assertMsg (!fpCfg.security.pam.services.rice-lock-password.fprintAuth) "rice-lock-password must disable fprintAuth";
        assert lib.assertMsg (fpCfg.security.pam.services ? rice-lock-fingerprint) "rice-lock-fingerprint must be declared when fingerprint.enable = true";
        assert lib.assertMsg (!fpCfg.security.pam.services.rice-lock-fingerprint.unixAuth) "rice-lock-fingerprint must disable unixAuth";
        assert lib.assertMsg fpCfg.security.pam.services.rice-lock-fingerprint.fprintAuth "rice-lock-fingerprint must enable fprintAuth";
        assert lib.assertMsg (!fpCfg.security.pam.services.sddm.fprintAuth) "sddm PAM must remain password-only when fingerprint.enable = true";
        assert lib.assertMsg (!fpCfg.security.pam.services.sddm-greeter.fprintAuth) "sddm-greeter PAM must remain password-only when fingerprint.enable = true";
        assert lib.assertMsg (!fpCfg.security.pam.services.login.fprintAuth) "login PAM must remain password-only when fingerprint.enable = true";
        assert lib.assertMsg (!fprintSddmCfg.security.pam.services.login.fprintAuth) "login PAM must remain password-only even if services.fprintd.enable is forced";
        assert lib.assertMsg fpCfg.security.pam.services.sudo.fprintAuth "sudo PAM must enable fprintAuth when fingerprint.enable = true";
        assert lib.assertMsg fpCfg.security.pam.services."polkit-1".fprintAuth "polkit-1 PAM must enable fprintAuth when fingerprint.enable = true";
        assert lib.assertMsg hmFp.services.hypridle.enable "hypridle must be active on physical host";
        assert lib.assertMsg (!hmFp.services.hypridle.settings.general.ignore_dbus_inhibit) "hypridle ignore_dbus_inhibit must be false";
        assert lib.assertMsg ((hmFp.services.hypridle.settings.general.before_sleep_cmd or "X") == "") "hypridle before_sleep_cmd must be empty";
        assert lib.assertMsg (hasTimeout 150 && hasTimeout 300 && hasTimeout 330 && hasTimeout 900) "hypridle listeners must configure 150/300/330/900s timeouts";
        assert lib.assertMsg (hmFp.systemd.user.services ? lock-before-sleep) "lock-before-sleep must be present on physical host";
          pkgs.runCommand "eval-idle-security" {
            nativeBuildInputs = [pkgs.gnugrep];
          } ''
            set -euo pipefail
            printf '%s\n' ${lib.escapeShellArg fpDrv} > $out
            hypridle_conf=${pkgs.writeText "hypridle.conf" hypridleConf}
            grep -q 'qs ipc call lock lock' "$hypridle_conf"
            grep -q 'hyprctl dispatch dpms on' "$hypridle_conf"
            grep -q 'hyprctl dispatch dpms off' "$hypridle_conf"
            grep -q '/sys/class/backlight' "$hypridle_conf"
            grep -q 'systemctl suspend' "$hypridle_conf"

            lbs_bin=${lib.escapeShellArg lockBeforeSleepExec}
            test -x "$lbs_bin"
            grep -q 'systemd-inhibit' "$lbs_bin"
            grep -q 'mode=delay' "$lbs_bin"
            watch_dir="$(tr ":='" "\n" < "$lbs_bin" | grep -E '^/nix/store/[^/]+-rice-lock-before-sleep-watch/bin$' | head -n1)"
            watch_bin="$watch_dir/rice-lock-before-sleep-watch"
            test -x "$watch_bin"
            grep -q 'PrepareForSleep' "$watch_bin"
            grep -q 'qs ipc call lock lock' "$watch_bin"
            grep -q 'qs ipc call lock status' "$watch_bin"
            grep -q '\.secure' "$watch_bin"
          '';

      eval-firefly = let
        fireflyCfg = self.nixosConfigurations.firefly.config;
        fireflyFailed = map (a: a.message) (lib.filter (a: !a.assertion) fireflyCfg.assertions);
        fireflyDrv = builtins.unsafeDiscardStringContext fireflyCfg.system.build.toplevel.drvPath;
        hmFirefly = fireflyCfg.home-manager.users.${fireflyCfg.nixos.user};
        gfxPkgNames = map (p: p.pname or p.name or "") fireflyCfg.hardware.graphics.extraPackages;
        hasGfxPkg = prefix: lib.any (n: n == prefix || lib.hasPrefix "${prefix}-" n) gfxPkgNames;
        idleListeners = hmFirefly.services.hypridle.settings.listener;
        hasIdleTimeout = t: builtins.any (l: (l.timeout or 0) == t) idleListeners;
      in
        assert lib.assertMsg (fireflyFailed == []) "firefly failed assertions: ${lib.concatStringsSep "; " fireflyFailed}";
        assert lib.assertMsg (fireflyCfg.nixos.host == "firefly") "firefly host mismatch";
        assert lib.assertMsg (fireflyCfg.nixos.user == "ratul") "firefly user mismatch";
        assert lib.assertMsg (fireflyCfg.nixos.hardware.profile == "intel") "firefly profile must be intel";
        assert lib.assertMsg fireflyCfg.nixos.hardware.intel.enable "firefly must enable intel hardware";
        assert lib.assertMsg (fireflyCfg.networking.hostId == "5ab03f50") "firefly hostId must be 5ab03f50";
        assert lib.assertMsg fireflyCfg.hardware.cpu.intel.updateMicrocode "firefly must enable Intel microcode";
        assert lib.assertMsg (builtins.elem "kvm-intel" fireflyCfg.boot.kernelModules) "firefly must include kvm-intel";
        assert lib.assertMsg (fireflyCfg.fileSystems."/".fsType == "btrfs") "firefly / must be btrfs";
        assert lib.assertMsg (builtins.elem "subvol=home" fireflyCfg.fileSystems."/home".options) "firefly /home must mount subvol=home";
        assert lib.assertMsg (builtins.elem "subvol=nix" fireflyCfg.fileSystems."/nix".options) "firefly /nix must mount subvol=nix";
        assert lib.assertMsg (fireflyCfg.swapDevices != []) "firefly must configure swapDevices";
        assert lib.assertMsg (hasGfxPkg "intel-media-driver") "intel profile must install intel-media-driver";
        assert lib.assertMsg (hasGfxPkg "vpl-gpu-rt") "intel profile must install vpl-gpu-rt";
        assert lib.assertMsg (hasGfxPkg "intel-vaapi-driver") "intel profile must install intel-vaapi-driver";
        assert lib.assertMsg (!(hasGfxPkg "libva-vdpau-driver")) "intel profile must omit legacy libva-vdpau-driver";
        assert lib.assertMsg (!(hasGfxPkg "libvdpau-va-gl")) "intel profile must omit legacy libvdpau-va-gl";
        assert lib.assertMsg ((fireflyCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "iHD") "intel profile must set LIBVA_DRIVER_NAME=iHD";
        assert lib.assertMsg fireflyCfg.services.power-profiles-daemon.enable "firefly must enable ppd";
        assert lib.assertMsg hmFirefly.programs.alacritty.enable "firefly must enable alacritty";
        assert lib.assertMsg fireflyCfg.services.fprintd.enable "firefly must enable fprintd";
        assert lib.assertMsg (fireflyCfg.nixos.login.blur == 15 && fireflyCfg.nixos.login.brightness == -0.15 && fireflyCfg.nixos.login.enableAnimations) "firefly SilentSDDM settings mismatch";
        assert lib.assertMsg (fireflyCfg.nixos.hyprland.monitors == ["eDP-1, 1920x1200@60, 0x0, 1.20"]) "firefly monitor mismatch";
        assert lib.assertMsg (fireflyCfg.nixos.hyprland.blur.enable && fireflyCfg.nixos.hyprland.shadow.enable && fireflyCfg.nixos.hyprland.animations.enable && fireflyCfg.nixos.hyprland.touchpad.enable) "firefly Hyprland effects and touchpad must be enabled";
        assert lib.assertMsg (hmFirefly.services.hypridle.enable && hasIdleTimeout 150 && hasIdleTimeout 300 && hasIdleTimeout 330 && hasIdleTimeout 900) "firefly hypridle timers mismatch";
          pkgs.runCommand "eval-firefly" {} ''
            printf '%s\n' ${lib.escapeShellArg fireflyDrv} > $out
          '';

      eval-profiles = let
        mkProfileCfg = profilePath: extra:
          (riceLib.mkHost {
            inherit inputs self system;
            host = null;
            extraModules =
              [
                ./hosts/vm/hardware.nix
                profilePath
                {
                  nixos = {
                    host = "synth";
                    user = "ratul";
                  };
                }
              ]
              ++ extra;
          }).config;

        evalClean = name: cfg: let
          failed = map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
          drv = builtins.unsafeDiscardStringContext cfg.system.build.toplevel.drvPath;
        in
          assert lib.assertMsg (failed == []) "${name} failed assertions: ${lib.concatStringsSep "; " failed}"; drv;

        intelCfg = mkProfileCfg ./profiles/intel.nix [];
        amdCfg = mkProfileCfg ./profiles/amd.nix [];
        amdRocmCfg = mkProfileCfg ./profiles/amd.nix [
          {nixos.hardware.amd.rocm.enable = true;}
        ];
        nvidiaCfg = mkProfileCfg ./profiles/nvidia.nix [];
        nvidiaOverrideCfg = mkProfileCfg ./profiles/nvidia.nix [
          {
            nixos.hardware.nvidia = {
              open = false;
              packageBranch = "beta";
            };
          }
        ];
        nvidiaLaptopCfg = mkProfileCfg ./profiles/nvidia-laptop.nix [
          {
            nixos.hardware.nvidia.prime = {
              intelBusId = "PCI:0:2:0";
              nvidiaBusId = "PCI:1:0:0";
            };
          }
        ];
        amdNvidiaHybridCfg = mkProfileCfg ./profiles/amd-nvidia-hybrid.nix [
          {
            nixos.hardware = {
              nvidia.prime = {
                amdgpuBusId = "PCI:5:0:0";
                nvidiaBusId = "PCI:1:0:0";
              };
              gpu.drmDevices = [
                "/dev/dri/card1"
                "/dev/dri/card0"
              ];
            };
          }
        ];
        primeSyncCfg = mkProfileCfg ./profiles/nvidia-laptop.nix [
          {
            nixos.hardware.nvidia.prime = {
              mode = "sync";
              intelBusId = "PCI:0:2:0";
              nvidiaBusId = "PCI:1:0:0";
            };
          }
        ];
        primeReverseSyncCfg = mkProfileCfg ./profiles/amd-nvidia-hybrid.nix [
          {
            nixos.hardware.nvidia.prime = {
              mode = "reverseSync";
              amdgpuBusId = "PCI:5:0:0";
              nvidiaBusId = "PCI:1:0:0";
            };
          }
        ];
        vmSynthCfg = mkProfileCfg ./profiles/vm.nix [];

        badNvidiaLaptopNullCfg = mkProfileCfg ./profiles/nvidia-laptop.nix [];
        badNvidiaLaptopPartialCfg = mkProfileCfg ./profiles/nvidia-laptop.nix [
          {nixos.hardware.nvidia.prime.intelBusId = "PCI:0:2:0";}
        ];
        badAmdHybridNullCfg = mkProfileCfg ./profiles/amd-nvidia-hybrid.nix [];

        failedMessages = cfg: map (a: a.message) (lib.filter (a: !a.assertion) cfg.assertions);
        assertFailsCleanly = name: cfg:
          assert lib.assertMsg (failedMessages cfg != []) "${name}: expected non-empty failed assertions";
          assert lib.assertMsg (!(builtins.tryEval cfg.system.build.toplevel.drvPath).success) "${name}: expected toplevel.drvPath evaluation to fail assertions"; true;

        intelDrv = evalClean "intel" intelCfg;
        amdDrv = evalClean "amd" amdCfg;
        amdRocmDrv = evalClean "amd-rocm" amdRocmCfg;
        nvidiaDrv = evalClean "nvidia" nvidiaCfg;
        nvidiaOverrideDrv = evalClean "nvidia-override" nvidiaOverrideCfg;
        nvidiaLaptopDrv = evalClean "nvidia-laptop" nvidiaLaptopCfg;
        amdNvidiaHybridDrv = evalClean "amd-nvidia-hybrid" amdNvidiaHybridCfg;
        primeSyncDrv = evalClean "prime-sync" primeSyncCfg;
        primeReverseSyncDrv = evalClean "prime-reverse-sync" primeReverseSyncCfg;
        vmSynthDrv = evalClean "vm-synth" vmSynthCfg;
      in
        assert lib.assertMsg (intelCfg.nixos.hardware.profile == "intel") "intel profile mismatch";
        assert lib.assertMsg (amdCfg.nixos.hardware.profile == "amd") "amd profile mismatch";
        assert lib.assertMsg amdCfg.nixos.hardware.amd.enable "amd hardware must be enabled";
        assert lib.assertMsg (!amdCfg.nixos.hardware.amd.rocm.enable) "amd rocm must default to false";
        assert lib.assertMsg (amdCfg.services.xserver.videoDrivers == ["amdgpu"]) "amd videoDrivers must be [amdgpu]";
        assert lib.assertMsg ((amdCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "radeonsi") "amd must set LIBVA_DRIVER_NAME=radeonsi";
        assert lib.assertMsg (!(lib.any (r: lib.hasInfix "/opt/rocm/hip" r) amdCfg.systemd.tmpfiles.rules)) "amd without rocm must not create /opt/rocm/hip";
        assert lib.assertMsg (lib.any (r: lib.hasInfix "/opt/rocm/hip" r && lib.hasInfix "clr" r) amdRocmCfg.systemd.tmpfiles.rules) "amd with rocm must create /opt/rocm/hip tmpfiles symlink to rocmPackages.clr";
        assert lib.assertMsg (nvidiaCfg.nixos.hardware.profile == "nvidia") "nvidia profile mismatch";
        assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.enable "nvidia hardware must be enabled";
        assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.open "nvidia open must default to true";
        assert lib.assertMsg (nvidiaCfg.nixos.hardware.nvidia.packageBranch == "stable") "nvidia packageBranch must default to stable";
        assert lib.assertMsg nvidiaCfg.nixos.hardware.nvidia.powerManagement.enable "nvidia powerManagement.enable must default to true";
        assert lib.assertMsg (!nvidiaCfg.nixos.hardware.nvidia.powerManagement.finegrained) "nvidia finegrained must default to false";
        assert lib.assertMsg (nvidiaCfg.services.xserver.videoDrivers == ["nvidia"]) "nvidia videoDrivers must be [nvidia]";
        assert lib.assertMsg (nvidiaCfg.hardware.nvidia.open == true && nvidiaCfg.hardware.nvidia.modesetting.enable && nvidiaCfg.hardware.nvidia.powerManagement.enable && nvidiaCfg.hardware.nvidia.nvidiaSettings) "nvidia hardware.nvidia defaults mismatch";
        assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "nvidia") "nvidia must set LIBVA_DRIVER_NAME=nvidia";
        assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.GBM_BACKEND or "") == "nvidia-drm") "nvidia must set GBM_BACKEND=nvidia-drm";
        assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.__GLX_VENDOR_LIBRARY_NAME or "") == "nvidia") "nvidia must set __GLX_VENDOR_LIBRARY_NAME=nvidia";
        assert lib.assertMsg ((nvidiaCfg.environment.sessionVariables.NVD_BACKEND or "") == "direct") "nvidia must set NVD_BACKEND=direct";
        assert lib.assertMsg (nvidiaCfg.nixos.hardware.gpu.noHardwareCursors == 1) "nvidia noHardwareCursors must be 1";
        assert lib.assertMsg (nvidiaOverrideCfg.hardware.nvidia.open == false) "nvidia open override must apply";
        assert lib.assertMsg (nvidiaOverrideCfg.hardware.nvidia.package == nvidiaOverrideCfg.boot.kernelPackages.nvidiaPackages.beta) "nvidia packageBranch override must select beta package";
        # nvidia-laptop
        assert lib.assertMsg (nvidiaLaptopCfg.nixos.hardware.profile == "nvidia-laptop") "nvidia-laptop profile mismatch";
        assert lib.assertMsg (nvidiaLaptopCfg.services.xserver.videoDrivers == ["nvidia"]) "nvidia-laptop videoDrivers must be [nvidia]";
        assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.open == true && nvidiaLaptopCfg.hardware.nvidia.powerManagement.enable && nvidiaLaptopCfg.hardware.nvidia.powerManagement.finegrained) "nvidia-laptop power/open defaults mismatch";
        assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.prime.offload.enable && nvidiaLaptopCfg.hardware.nvidia.prime.offload.enableOffloadCmd) "nvidia-laptop PRIME offload mismatch";
        assert lib.assertMsg (nvidiaLaptopCfg.hardware.nvidia.prime.intelBusId == "PCI:0:2:0" && nvidiaLaptopCfg.hardware.nvidia.prime.nvidiaBusId == "PCI:1:0:0") "nvidia-laptop PRIME bus IDs mismatch";
        assert lib.assertMsg ((nvidiaLaptopCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "iHD") "nvidia-laptop must set LIBVA_DRIVER_NAME=iHD";
        assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? GBM_BACKEND)) "nvidia-laptop must omit global GBM_BACKEND";
        assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "nvidia-laptop must omit global __GLX_VENDOR_LIBRARY_NAME";
        assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? NVD_BACKEND)) "nvidia-laptop must omit global NVD_BACKEND";
        assert lib.assertMsg (!(nvidiaLaptopCfg.environment.sessionVariables ? AQ_DRM_DEVICES)) "nvidia-laptop must omit AQ_DRM_DEVICES when drmDevices is empty";
        assert lib.assertMsg (nvidiaLaptopCfg.nixos.hardware.gpu.noHardwareCursors == 2) "nvidia-laptop noHardwareCursors must be 2";
        # amd-nvidia-hybrid
        assert lib.assertMsg (amdNvidiaHybridCfg.nixos.hardware.profile == "amd-nvidia-hybrid") "amd-nvidia-hybrid profile mismatch";
        assert lib.assertMsg (amdNvidiaHybridCfg.services.xserver.videoDrivers == ["nvidia"]) "amd-nvidia-hybrid videoDrivers must be [nvidia]";
        assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.open == true && amdNvidiaHybridCfg.hardware.nvidia.powerManagement.enable && amdNvidiaHybridCfg.hardware.nvidia.powerManagement.finegrained) "amd-nvidia-hybrid power/open defaults mismatch";
        assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.prime.offload.enable && amdNvidiaHybridCfg.hardware.nvidia.prime.offload.enableOffloadCmd) "amd-nvidia-hybrid PRIME offload mismatch";
        assert lib.assertMsg (amdNvidiaHybridCfg.hardware.nvidia.prime.amdgpuBusId == "PCI:5:0:0" && amdNvidiaHybridCfg.hardware.nvidia.prime.nvidiaBusId == "PCI:1:0:0") "amd-nvidia-hybrid PRIME bus IDs mismatch";
        assert lib.assertMsg ((amdNvidiaHybridCfg.environment.sessionVariables.LIBVA_DRIVER_NAME or "") == "radeonsi") "amd-nvidia-hybrid must set LIBVA_DRIVER_NAME=radeonsi";
        assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? GBM_BACKEND)) "amd-nvidia-hybrid must omit global GBM_BACKEND";
        assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "amd-nvidia-hybrid must omit global __GLX_VENDOR_LIBRARY_NAME";
        assert lib.assertMsg (!(amdNvidiaHybridCfg.environment.sessionVariables ? NVD_BACKEND)) "amd-nvidia-hybrid must omit global NVD_BACKEND";
        assert lib.assertMsg ((amdNvidiaHybridCfg.environment.sessionVariables.AQ_DRM_DEVICES or "") == "/dev/dri/card1:/dev/dri/card0") "amd-nvidia-hybrid must join drmDevices into AQ_DRM_DEVICES";
        assert lib.assertMsg (amdNvidiaHybridCfg.nixos.hardware.gpu.noHardwareCursors == 2) "amd-nvidia-hybrid noHardwareCursors must be 2";
        # PRIME sync and reverseSync modes
        assert lib.assertMsg (primeSyncCfg.hardware.nvidia.prime.sync.enable && !primeSyncCfg.hardware.nvidia.prime.offload.enable && !primeSyncCfg.hardware.nvidia.powerManagement.finegrained) "prime.mode=sync mismatch";
        assert lib.assertMsg (!(primeSyncCfg.environment.sessionVariables ? GBM_BACKEND) && !(primeSyncCfg.environment.sessionVariables ? __GLX_VENDOR_LIBRARY_NAME)) "prime.mode=sync must still omit global GBM_BACKEND and __GLX_VENDOR_LIBRARY_NAME";
        assert lib.assertMsg (primeReverseSyncCfg.hardware.nvidia.prime.reverseSync.enable && primeReverseSyncCfg.hardware.nvidia.prime.offload.enableOffloadCmd && !primeReverseSyncCfg.hardware.nvidia.prime.sync.enable) "prime.mode=reverseSync mismatch";
        # Negative PRIME null bus ID assertions
        assert assertFailsCleanly "nvidia-laptop-null-bus" badNvidiaLaptopNullCfg;
        assert assertFailsCleanly "nvidia-laptop-partial-bus" badNvidiaLaptopPartialCfg;
        assert assertFailsCleanly "amd-nvidia-hybrid-null-bus" badAmdHybridNullCfg;
          pkgs.runCommand "eval-profiles" {} ''
            printf '%s\n' \
              ${lib.escapeShellArg intelDrv} \
              ${lib.escapeShellArg amdDrv} \
              ${lib.escapeShellArg amdRocmDrv} \
              ${lib.escapeShellArg nvidiaDrv} \
              ${lib.escapeShellArg nvidiaOverrideDrv} \
              ${lib.escapeShellArg nvidiaLaptopDrv} \
              ${lib.escapeShellArg amdNvidiaHybridDrv} \
              ${lib.escapeShellArg primeSyncDrv} \
              ${lib.escapeShellArg primeReverseSyncDrv} \
              ${lib.escapeShellArg vmSynthDrv} > $out
          '';
    };
  };
}
