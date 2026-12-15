{
  config,
  lib,
  pkgs,
  osConfig ? null,
  ...
}: let
  toLua = lib.generators.toLua {};
  hasOs = osConfig != null && osConfig ? nixos;
  hyprCfg =
    if hasOs && osConfig.nixos ? hyprland
    then osConfig.nixos.hyprland
    else {
      monitors = [", preferred, auto, 1"];
      blur.enable = true;
      shadow.enable = true;
      animations.enable = true;
      touchpad.enable = true;
    };
  hardwareProfile =
    if hasOs && osConfig.nixos ? hardware && osConfig.nixos.hardware ? profile
    then osConfig.nixos.hardware.profile
    else "vm";
  softwareRender =
    hasOs
    && osConfig.nixos ? hardware
    && osConfig.nixos.hardware ? vm
    && (osConfig.nixos.hardware.vm.softwareRender or false);
  noHardwareCursors =
    if hasOs && osConfig.nixos ? hardware && osConfig.nixos.hardware ? gpu
    then osConfig.nixos.hardware.gpu.noHardwareCursors or null
    else null;
  defaultTerminal =
    if hasOs && osConfig.nixos ? terminal && osConfig.nixos.terminal ? default
    then osConfig.nixos.terminal.default
    else "alacritty";
  wallpaperDir =
    if hasOs && osConfig.nixos ? theme && osConfig.nixos.theme ? wallpaperDir
    then toString osConfig.nixos.theme.wallpaperDir
    else toString ../../../assets/wallpapers;
  powerBackend =
    if hasOs && osConfig.nixos ? power && osConfig.nixos.power ? backend
    then osConfig.nixos.power.backend
    else "none";

  riceHyprVars = {
    isVm = hardwareProfile == "vm";
    softwareRender = hardwareProfile == "vm" && softwareRender;
    noHardwareCursors = noHardwareCursors;
    monitors = hyprCfg.monitors;
    blurEnable = hyprCfg.blur.enable;
    shadowEnable = hyprCfg.shadow.enable;
    animationsEnable = hyprCfg.animations.enable;
    touchpadEnable = hyprCfg.touchpad.enable;
    terminal = defaultTerminal;
    dbusUpdateBin = "${pkgs.dbus}/bin/dbus-update-activation-environment";
    wlPasteBin = "${pkgs.wl-clipboard}/bin/wl-paste";
    cliphistBin = "${pkgs.cliphist}/bin/cliphist";
    quickshellBin = "${pkgs.quickshell}/bin/quickshell";
    desktopShellPath = "${pkgs.rice-shell}/share/nixos-rice/shell";
    riceThemeBin = "${pkgs.rice-theme}/bin/rice-theme";
    wallpaperDir = wallpaperDir;
    powerBackend = powerBackend;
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

      require("rice.vars")
      require("rice.settings")
      require("rice.animations")
      require("rice.rules")
      require("rice.keybinds")
      require("rice.startup")
    '';
    extraLuaFiles = {
      "rice.vars" = {
        autoLoad = false;
        content = ''
          RICE_HYPR = ${toLua riceHyprVars}
        '';
      };
      "rice.colors" = {
        autoLoad = false;
        content = ./lua/colors.lua;
      };
      "rice.settings" = {
        autoLoad = false;
        content = ./lua/settings.lua;
      };
      "rice.animations" = {
        autoLoad = false;
        content = ./lua/animations.lua;
      };
      "rice.rules" = {
        autoLoad = false;
        content = ./lua/rules.lua;
      };
      "rice.keybinds" = {
        autoLoad = false;
        content = ./lua/keybinds.lua;
      };
      "rice.startup" = {
        autoLoad = false;
        content = ./lua/startup.lua;
      };
    };
  };

  # Neutralize Home Manager's default `hyprctl reload` onChange hook:
  # reloading a Lua config re-executes the script and desyncs __lua keybind dispatch.
  xdg.configFile."hypr/hyprland.lua".onChange = lib.mkForce "";
}
