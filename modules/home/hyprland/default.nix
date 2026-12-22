{
  config,
  lib,
  pkgs,
  ...
}: let
  stateLib = import ../../../lib/state.nix {inherit lib;};
  toLua = lib.generators.toLua {};
  hostCtx = config.desktop.host;
  hyprCfg = hostCtx.hyprland;
  hardwareProfile = hostCtx.hardware.profile;
  softwareRender = hostCtx.hardware.vm.softwareRender;
  noHardwareCursors = hostCtx.hardware.gpu.noHardwareCursors;
  defaultTerminal = hostCtx.terminal.default;

  nixosHyprVars = {
    isVm = hardwareProfile == "vm";
    softwareRender = hardwareProfile == "vm" && softwareRender;
    noHardwareCursors = noHardwareCursors;
    monitors = hyprCfg.monitors;
    blurEnable = hyprCfg.blur.enable;
    shadowEnable = hyprCfg.shadow.enable;
    animationsEnable = hyprCfg.animations.enable;
    touchpadEnable = hyprCfg.touchpad.enable;
    keyboardLayout = hyprCfg.keyboardLayout;
    keyboardVariant = hyprCfg.keyboardVariant;
    terminal = defaultTerminal;
    dbusUpdateBin = "${pkgs.dbus}/bin/dbus-update-activation-environment";
    wlPasteBin = "${pkgs.wl-clipboard}/bin/wl-paste";
    cliphistBin = "${pkgs.cliphist}/bin/cliphist";
    quickshellBin = "${pkgs.quickshell}/bin/quickshell";
    desktopShellPath = config.desktop.shellEnv.NIXOS_SHELL_PATH;
    shellEnv = config.desktop.shellEnv;
    hyprColorsFile = stateLib.generatedPath config.xdg.stateHome "hyprland-colors.lua";
    hyprSettingsFile = stateLib.generatedPath config.xdg.stateHome stateLib.files.hyprlandSettingsLua;
    visualDefaults = {
      gaps_in = hyprCfg.gapsIn;
      gaps_out = hyprCfg.gapsOut;
      border_size = hyprCfg.borderSize;
      rounding = hyprCfg.rounding;
    };
  };
in {
  services.hyprpolkitagent.enable = true;

  home.packages = with pkgs; [
    wl-clipboard
    cliphist
    grim
    slurp
    satty
    hyprpicker
    playerctl
    brightnessctl
  ];

  wayland.windowManager.hyprland = {
    enable = true;
    package = null;
    portalPackage = null;
    configType = "lua";
    systemd = {
      enable = true;
      enableXdgAutostart = true;
      variables = ["--all"];
    };
    xwayland.enable = true;
    settings = {
      config = {
        misc = {
          disable_autoreload = true;
        };
      };
    };
    extraConfig = ''
      local hm_xdg_config_home = os.getenv("XDG_CONFIG_HOME") or ${toLua config.xdg.configHome}
      package.path = hm_xdg_config_home .. "/hypr/?.lua;" .. hm_xdg_config_home .. "/hypr/?/init.lua;" .. package.path

      require("nixos.vars")
      require("nixos.settings")
      require("nixos.animations")
      require("nixos.rules")
      require("nixos.keybinds")
      require("nixos.startup")
    '';
    extraLuaFiles = {
      "nixos.vars" = {
        autoLoad = false;
        content = ''
          NIXOS_HYPR = ${toLua nixosHyprVars}
        '';
      };
      "nixos.colors" = {
        autoLoad = false;
        content = ./lua/colors.lua;
      };
      "nixos.settings" = {
        autoLoad = false;
        content = ./lua/settings.lua;
      };
      "nixos.animations" = {
        autoLoad = false;
        content = ./lua/animations.lua;
      };
      "nixos.rules" = {
        autoLoad = false;
        content = ./lua/rules.lua;
      };
      "nixos.keybinds" = {
        autoLoad = false;
        content = ./lua/keybinds.lua;
      };
      "nixos.startup" = {
        autoLoad = false;
        content = ./lua/startup.lua;
      };
    };
  };

  # Neutralize Home Manager's default `hyprctl reload` onChange hook:
  # reloading a Lua config re-executes the script and desyncs __lua keybind dispatch.
  xdg.configFile."hypr/hyprland.lua".onChange = lib.mkForce "";

  # Default Satty save path in ~/Pictures/Screenshots
  xdg.configFile."satty/config.toml".text = ''
    [general]
    output-filename = "${config.home.homeDirectory}/Pictures/Screenshots/satty-%Y-%m-%d_%H-%M-%S.png"
  '';

  home.activation.ensureScreenshotsDir = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run mkdir -p ${lib.escapeShellArg "${config.home.homeDirectory}/Pictures/Screenshots"}
  '';
}
