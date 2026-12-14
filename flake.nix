{
  description = "nixos-rice: Multi-profile NixOS + Hyprland + Quickshell Material You configuration";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    silentSDDM = {
      url = "github:uiriansan/SilentSDDM";
      inputs.nixpkgs.follows = "nixpkgs";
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
      rice-theme = pkgsWithOverlay.rice-theme;
    };

    nixosConfigurations = {
      vm = riceLib.mkHost {
        inherit inputs self system;
        host = "vm";
      };
    };

    checks.${system} = let
      vmCfg = self.nixosConfigurations.vm.config;
      vmToplevelDrv = builtins.unsafeDiscardStringContext vmCfg.system.build.toplevel.drvPath;
      hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
      physicalTestSystem = riceLib.mkHost {
        inherit inputs self system;
        host = null;
        extraModules = [
          ./hosts/vm/hardware.nix
          ({lib, ...}: {
            nixos = {
              host = "firefly";
              user = "ratul";
              hardware.profile = "intel";
              hyprland = {
                monitors = ["eDP-1, 1920x1200@60, 0x0, 1.20"];
                blur.enable = true;
                shadow.enable = true;
                animations.enable = true;
                touchpad.enable = true;
              };
            };
          })
        ];
      };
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
      physicalCfg = physicalTestSystem.config;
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
      assert lib.assertMsg (vmCfg.environment.sessionVariables.XDG_SESSION_TYPE or "" == "wayland") "XDG_SESSION_TYPE must be wayland";
      assert lib.assertMsg (vmCfg.environment.sessionVariables.XDG_CURRENT_DESKTOP or "" == "Hyprland") "XDG_CURRENT_DESKTOP must be Hyprland";
      assert lib.assertMsg (vmCfg.environment.sessionVariables.NIXOS_OZONE_WL or "" == "1") "NIXOS_OZONE_WL must be 1";
      assert lib.assertMsg (!vmCfg.nixos.hardware.vm.softwareRender) "nixos.hardware.vm.softwareRender default must be false";
      assert lib.assertMsg ((swRenderCfg.environment.sessionVariables.WLR_RENDERER_ALLOW_SOFTWARE or "") == "1") "softwareRender must set WLR_RENDERER_ALLOW_SOFTWARE=1";
      assert lib.assertMsg ((swRenderCfg.environment.sessionVariables.LIBGL_ALWAYS_SOFTWARE or "") == "1") "softwareRender must set LIBGL_ALWAYS_SOFTWARE=1";
      assert lib.assertMsg (vmCfg.nixos.hyprland.monitors == ["Virtual-1, 1920x1080@60, auto, 1"]) "vm default monitor must be Virtual-1";
      assert lib.assertMsg (!vmCfg.nixos.hyprland.blur.enable) "vm blur must be disabled by default";
      assert lib.assertMsg (!vmCfg.nixos.hyprland.shadow.enable) "vm shadow must be disabled by default";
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
      assert lib.assertMsg (!(builtins.tryEval badRuntimeSddmSystem.config.system.build.toplevel.drvPath).success) "runtime $HOME sddmWallpaper must fail evaluation assertion"; true;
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

      hyprland-lua = import ./checks/hyprland-lua.nix {
        inherit lib pkgs pkgsWithOverlay vmCfg;
        physicalCfg = physicalTestSystem.config;
        wallpaper = vmCfg.nixos.theme.wallpaper;
      };

      login = import ./checks/login.nix {
        inherit lib pkgs vmCfg physicalCfg sddmOverrideCfg;
      };
    };
  };
}
