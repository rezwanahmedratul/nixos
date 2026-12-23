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
  ds = nixos.desktopShell or {};
  dsBar = ds.bar or {};
  dsBarStyles = dsBar.styles or {};
  dsCc = ds.controlCenter or {};
  dsCcStyles = dsCc.styles or {};
  dsLauncher = ds.launcher or {};
  dsNotif = ds.notifications or {};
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

    desktopShell = {
      font = ds.font or "Google Sans Flex";
      bar = {
        topMargin = dsBar.topMargin or 0;
        sideMargin = dsBar.sideMargin or 4;
        spacing = dsBar.spacing or 3;
        contentScale = dsBar.contentScale or 1.0;
        popupGap = dsBar.popupGap or 8;
        joinedGroups = dsBar.joinedGroups or [["wifi" "bluetooth" "audio" "battery"]];
        styles = {
          clock = dsBarStyles.clock or "inline";
          tray = dsBarStyles.tray or "icons";
          notifications = dsBarStyles.notifications or "dot";
        };
      };
      controlCenter = {
        layout = dsCc.layout or "two-columns";
        cardBehindBlocks = dsCc.cardBehindBlocks or true;
        styles = {
          sliders = dsCcStyles.sliders or "thin";
          bigTiles = dsCcStyles.bigTiles or "pill";
          tiles = dsCcStyles.tiles or "round";
          gauges = dsCcStyles.gauges or "tiles";
        };
      };
      launcher = {
        modes = dsLauncher.modes or true;
        width = dsLauncher.width or "wide";
        density = dsLauncher.density or "compact";
        searchPosition = dsLauncher.searchPosition or "bottom";
        modeBar = dsLauncher.modeBar or false;
      };
      notifications = {
        showIcons = dsNotif.showIcons or true;
        progress = dsNotif.progress or false;
        inlineReply = dsNotif.inlineReply or true;
      };
    };

    bar = {
      height = bar.height or 38;
      clock24h = bar.clock24h or false;
      show = {
        launcher = barShow.launcher or true;
        workspaces = barShow.workspaces or true;
        clock = barShow.clock or true;
        weather = barShow.weather or true;
        indicators = barShow.indicators or true;
        tray = barShow.tray or true;
        notifications = barShow.notifications or true;
        todo = barShow.todo or false;
        wifi = barShow.wifi or true;
        bluetooth = barShow.bluetooth or true;
        audio = barShow.audio or true;
        battery = barShow.battery or true;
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
    dsCfg = hostCtx.desktopShell;
    dsBarCfg = dsCfg.bar;
    dsBarStylesCfg = dsBarCfg.styles;
    dsCcCfg = dsCfg.controlCenter;
    dsCcStylesCfg = dsCcCfg.styles;
    dsLauncherCfg = dsCfg.launcher;
    dsNotifCfg = dsCfg.notifications;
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
    NIXOS_BAR_SHOW_LAUNCHER = boolFlag barShowCfg.launcher;
    NIXOS_BAR_SHOW_WORKSPACES = boolFlag barShowCfg.workspaces;
    NIXOS_BAR_SHOW_CLOCK = boolFlag barShowCfg.clock;
    NIXOS_BAR_SHOW_WEATHER = boolFlag barShowCfg.weather;
    NIXOS_BAR_SHOW_INDICATORS = boolFlag barShowCfg.indicators;
    NIXOS_BAR_SHOW_TRAY = boolFlag barShowCfg.tray;
    NIXOS_BAR_SHOW_NOTIFICATIONS = boolFlag barShowCfg.notifications;
    NIXOS_BAR_SHOW_TODO = boolFlag barShowCfg.todo;
    NIXOS_BAR_SHOW_WIFI = boolFlag barShowCfg.wifi;
    NIXOS_BAR_SHOW_BLUETOOTH = boolFlag barShowCfg.bluetooth;
    NIXOS_BAR_SHOW_AUDIO = boolFlag barShowCfg.audio;
    NIXOS_BAR_SHOW_BATTERY = boolFlag barShowCfg.battery;
    NIXOS_SHELL_FONT = dsCfg.font;
    NIXOS_SHELL_BAR_TOP_MARGIN = toString dsBarCfg.topMargin;
    NIXOS_SHELL_BAR_SIDE_MARGIN = toString dsBarCfg.sideMargin;
    NIXOS_SHELL_BAR_SPACING = toString dsBarCfg.spacing;
    NIXOS_SHELL_BAR_CONTENT_SCALE = builtins.toJSON dsBarCfg.contentScale;
    NIXOS_SHELL_BAR_POPUP_GAP = toString dsBarCfg.popupGap;
    NIXOS_SHELL_BAR_JOINED_GROUPS = builtins.toJSON dsBarCfg.joinedGroups;
    NIXOS_SHELL_BAR_STYLE_CLOCK = dsBarStylesCfg.clock;
    NIXOS_SHELL_BAR_STYLE_TRAY = dsBarStylesCfg.tray;
    NIXOS_SHELL_BAR_STYLE_NOTIFICATIONS = dsBarStylesCfg.notifications;
    NIXOS_SHELL_CC_LAYOUT = dsCcCfg.layout;
    NIXOS_SHELL_CC_CARD_BEHIND_BLOCKS = boolFlag dsCcCfg.cardBehindBlocks;
    NIXOS_SHELL_CC_STYLE_SLIDERS = dsCcStylesCfg.sliders;
    NIXOS_SHELL_CC_STYLE_BIG_TILES = dsCcStylesCfg.bigTiles;
    NIXOS_SHELL_CC_STYLE_TILES = dsCcStylesCfg.tiles;
    NIXOS_SHELL_CC_STYLE_GAUGES = dsCcStylesCfg.gauges;
    NIXOS_SHELL_LAUNCHER_MODES = boolFlag dsLauncherCfg.modes;
    NIXOS_SHELL_LAUNCHER_WIDTH = dsLauncherCfg.width;
    NIXOS_SHELL_LAUNCHER_DENSITY = dsLauncherCfg.density;
    NIXOS_SHELL_LAUNCHER_SEARCH_POSITION = dsLauncherCfg.searchPosition;
    NIXOS_SHELL_LAUNCHER_MODE_BAR = boolFlag dsLauncherCfg.modeBar;
    NIXOS_SHELL_NOTIFICATIONS_SHOW_ICONS = boolFlag dsNotifCfg.showIcons;
    NIXOS_SHELL_NOTIFICATIONS_PROGRESS = boolFlag dsNotifCfg.progress;
    NIXOS_SHELL_NOTIFICATIONS_INLINE_REPLY = boolFlag dsNotifCfg.inlineReply;
  };
}
