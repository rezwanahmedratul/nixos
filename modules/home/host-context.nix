{
  config,
  lib,
  pkgs,
  self,
  osConfig ? null,
  ...
}: let
  hasOs = osConfig != null && osConfig ? nixos;
  nixos =
    if hasOs
    then osConfig.nixos
    else {};
  hw = nixos.hardware or {};
  hypr = nixos.hyprland or {};
  idle = nixos.idle or {};
  theme = nixos.theme or {};
  term = nixos.terminal or {};
  bar = nixos.bar or {};
  barShow = bar.show or {};
  lucid = nixos.lucid or {};
  lucidBar = lucid.bar or {};
  apps = nixos.apps or {};
  ai = apps.ai or {};
  git = nixos.git or {};
in {
  options.desktop.host = lib.mkOption {
    type = lib.types.attrs;
    internal = true;
    description = "Reactive Home Manager view of Host options (sourced from osConfig.nixos with standalone fallbacks).";
  };

  options.desktop.shellEnv = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    internal = true;
    description = "Single source of truth for Desktop Shell runtime environment variables shared by Home Manager and Hyprland startup.";
  };

  config.desktop.host = {
    host = nixos.host or "standalone";
    user = nixos.user or "ratul";
    home = {
      stateVersion = (nixos.home or {}).stateVersion or "25.11";
    };

    git = {
      userName = git.userName or null;
      userEmail = git.userEmail or null;
    };

    power = {
      backend = (nixos.power or {}).backend or "none";
    };

    hardware = {
      profile = hw.profile or "vm";
      vm = {
        softwareRender = (hw.vm or {}).softwareRender or false;
      };
      gpu = {
        noHardwareCursors = (hw.gpu or {}).noHardwareCursors or null;
      };
    };

    theme = {
      wallpaper = toString (theme.wallpaper or "${../../wallpaper}/tree.png");
      wallpaperDir = toString (theme.wallpaperDir or ../../wallpaper);
      writableWallpaperDir = theme.writableWallpaperDir or null;
      mode = theme.mode or "dark";
      scheme = theme.scheme or "tonal-spot";
    };

    idle = {
      enable = idle.enable or false;
      dimTimeout = idle.dimTimeout or 150;
      lockTimeout = idle.lockTimeout or 300;
      dpmsTimeout = idle.dpmsTimeout or 330;
      suspendTimeout = idle.suspendTimeout or 900;
    };

    hyprland = {
      monitors = hypr.monitors or [", preferred, auto, 1"];
      blur.enable = (hypr.blur or {}).enable or true;
      shadow.enable = (hypr.shadow or {}).enable or true;
      animations.enable = (hypr.animations or {}).enable or true;
      touchpad.enable = (hypr.touchpad or {}).enable or true;
      gapsIn = hypr.gapsIn or 4;
      gapsOut = hypr.gapsOut or 4;
      borderSize = hypr.borderSize or 0;
      rounding = hypr.rounding or 12;
      keyboardLayout = hypr.keyboardLayout or "us";
      keyboardVariant = hypr.keyboardVariant or "";
    };

    terminal = {
      default = term.default or "alacritty";
      alacritty.enable = (term.alacritty or {}).enable or true;
      kitty.enable = (term.kitty or {}).enable or false;
      ghostty.enable = (term.ghostty or {}).enable or false;
    };

    shellStyle = nixos.shellStyle or "clean";

    lucid = {
      font = lucid.font or "Google Sans Flex";
      jellyMotion = lucid.jellyMotion or true;
      expressiveShapes = lucid.expressiveShapes or true;
      glassEnable = lucid.glassEnable or true;
      glassOpacity = lucid.glassOpacity or 0.85;
      palette = lucid.palette or "matugen";
      bar = {
        shape = lucidBar.shape or "islands";
        position = lucidBar.position or "top";
        joinedGroups = lucidBar.joinedGroups or [];
      };
      controlCenterLayout = lucid.controlCenterLayout or "grid";
      launcherModes = lucid.launcherModes or true;
      groupedNotifications = lucid.groupedNotifications or true;
      notchOsd = lucid.notchOsd or true;
      overviewAndSession = lucid.overviewAndSession or true;
      widgets = lucid.widgets or [];
    };

    bar = {
      height = bar.height or 38;
      clock24h = bar.clock24h or false;
      workspaceStyle = bar.workspaceStyle or "omanix";
      show = {
        launcher = barShow.launcher or true;
        workspaces = barShow.workspaces or true;
        clock = barShow.clock or true;
        indicators = barShow.indicators or true;
        tray = barShow.tray or true;
        notifications = barShow.notifications or true;
        todo = barShow.todo or false;
        wifi = barShow.wifi or true;
        bluetooth = barShow.bluetooth or true;
        audio = barShow.audio or true;
        battery = barShow.battery or true;
        controlCenter = barShow.controlCenter or true;
      };
    };

    apps = {
      libreoffice.enable = (apps.libreoffice or {}).enable or false;
      telegram.enable = (apps.telegram or {}).enable or false;
      obsStudio.enable = (apps.obsStudio or {}).enable or false;
      vscode.enable = (apps.vscode or {}).enable or false;
      antigravity.enable = (apps.antigravity or {}).enable or false;
      ai = {
        claudeCode.enable = (ai.claudeCode or {}).enable or false;
        openCode.enable = (ai.openCode or {}).enable or false;
        geminiCli.enable = (ai.geminiCli or {}).enable or false;
      };
    };
  };

  config.desktop.shellEnv = let
    hostCtx = config.desktop.host;
    hyprCfg = hostCtx.hyprland;
    barCfg = hostCtx.bar;
    barShowCfg = barCfg.show;
    lucidCfg = hostCtx.lucid;
    lucidBarCfg = lucidCfg.bar;
    boolFlag = b:
      if b
      then "1"
      else "0";
    writableWallpaperDir =
      if hostCtx.theme.writableWallpaperDir != null
      then hostCtx.theme.writableWallpaperDir
      else "${config.home.homeDirectory}/nixos/wallpaper";
  in {
    NIXOS_THEME_BIN = "${pkgs.nixos-theme}/bin/nixos-theme";
    NIXOS_SHELL_PATH = "${pkgs.nixos-shell}/share/nixos/shell";
    NIXOS_WALLPAPER_DIR = writableWallpaperDir;
    NIXOS_WALLHAVEN_DIR = "${config.xdg.stateHome}/nixos/${self.lib.state.subdirs.wallpapers}";
    NIXOS_FALLBACK_WALLPAPER_DIR = hostCtx.theme.wallpaperDir;
    NIXOS_POWER_BACKEND = hostCtx.power.backend;
    NIXOS_CURL_BIN = "${pkgs.curl}/bin/curl";
    NIXOS_ZENITY_BIN = "${pkgs.zenity}/bin/zenity";
    NIXOS_YDOTOOL_BIN = "${pkgs.ydotool}/bin/ydotool";
    NIXOS_HYPR_BLUR = boolFlag hyprCfg.blur.enable;
    NIXOS_HYPR_SHADOW = boolFlag hyprCfg.shadow.enable;
    NIXOS_HYPR_ANIMATIONS = boolFlag hyprCfg.animations.enable;
    NIXOS_BAR_HEIGHT = toString barCfg.height;
    NIXOS_BAR_CLOCK_24H = boolFlag barCfg.clock24h;
    NIXOS_BAR_WORKSPACE_STYLE = barCfg.workspaceStyle;
    NIXOS_BAR_SHOW_LAUNCHER = boolFlag barShowCfg.launcher;
    NIXOS_BAR_SHOW_WORKSPACES = boolFlag barShowCfg.workspaces;
    NIXOS_BAR_SHOW_CLOCK = boolFlag barShowCfg.clock;
    NIXOS_BAR_SHOW_INDICATORS = boolFlag barShowCfg.indicators;
    NIXOS_BAR_SHOW_TRAY = boolFlag barShowCfg.tray;
    NIXOS_BAR_SHOW_NOTIFICATIONS = boolFlag barShowCfg.notifications;
    NIXOS_BAR_SHOW_TODO = boolFlag barShowCfg.todo;
    NIXOS_BAR_SHOW_WIFI = boolFlag barShowCfg.wifi;
    NIXOS_BAR_SHOW_BLUETOOTH = boolFlag barShowCfg.bluetooth;
    NIXOS_BAR_SHOW_AUDIO = boolFlag barShowCfg.audio;
    NIXOS_BAR_SHOW_BATTERY = boolFlag barShowCfg.battery;
    NIXOS_BAR_SHOW_CONTROL_CENTER = boolFlag barShowCfg.controlCenter;
    NIXOS_SHELL_STYLE = hostCtx.shellStyle;
    NIXOS_LUCID_FONT = lucidCfg.font;
    NIXOS_LUCID_JELLY_MOTION = boolFlag lucidCfg.jellyMotion;
    NIXOS_LUCID_EXPRESSIVE_SHAPES = boolFlag lucidCfg.expressiveShapes;
    NIXOS_LUCID_GLASS_ENABLE = boolFlag lucidCfg.glassEnable;
    NIXOS_LUCID_GLASS_OPACITY = builtins.toJSON lucidCfg.glassOpacity;
    NIXOS_LUCID_PALETTE =
      if hostCtx.shellStyle == "lucid"
      then lucidCfg.palette
      else "matugen";
    NIXOS_LUCID_BAR_SHAPE = lucidBarCfg.shape;
    NIXOS_LUCID_BAR_POSITION = lucidBarCfg.position;
    NIXOS_LUCID_BAR_JOINED_GROUPS = builtins.toJSON lucidBarCfg.joinedGroups;
    NIXOS_LUCID_CONTROL_CENTER_LAYOUT = lucidCfg.controlCenterLayout;
    NIXOS_LUCID_LAUNCHER_MODES = boolFlag lucidCfg.launcherModes;
    NIXOS_LUCID_GROUPED_NOTIFICATIONS = boolFlag lucidCfg.groupedNotifications;
    NIXOS_LUCID_NOTCH_OSD = boolFlag lucidCfg.notchOsd;
    NIXOS_LUCID_OVERVIEW_AND_SESSION = boolFlag lucidCfg.overviewAndSession;
    NIXOS_LUCID_WIDGETS = builtins.toJSON lucidCfg.widgets;
  };
}
