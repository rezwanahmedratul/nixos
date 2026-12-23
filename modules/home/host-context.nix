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
  lucidBarStyles = lucidBar.styles or {};
  lucidCc = lucid.controlCenter or {};
  lucidCcStyles = lucidCc.styles or {};
  lucidLauncher = lucid.launcher or {};
  lucidNotif = lucid.notifications or {};
  lucidOsd = lucid.osd or {};
  lucidSession = lucid.session or {};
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
      bar = {
        shape = lucidBar.shape or "islands";
        position = lucidBar.position or "top";
        topMargin = lucidBar.topMargin or 10;
        sideMargin = lucidBar.sideMargin or 16;
        spacing = lucidBar.spacing or 8;
        notchFlare = lucidBar.notchFlare or 14;
        fullCorner = lucidBar.fullCorner or 0;
        hoverGrow = lucidBar.hoverGrow or 3;
        contentScale = lucidBar.contentScale or 1.0;
        joinedGroups = lucidBar.joinedGroups or [];
        joinDividers = lucidBar.joinDividers or true;
        popupNotched = lucidBar.popupNotched or false;
        popupGap = lucidBar.popupGap or 8;
        styles = {
          clock = lucidBarStyles.clock or "accent";
          tray = lucidBarStyles.tray or "icons";
          notifications = lucidBarStyles.notifications or "badge";
          workspaces = lucidBarStyles.workspaces or "inherit";
        };
      };
      controlCenter = {
        layout = lucidCc.layout or "column";
        cardBehindBlocks = lucidCc.cardBehindBlocks or true;
        styles = {
          sliders = lucidCcStyles.sliders or "bold";
          bigTiles = lucidCcStyles.bigTiles or "pill";
          tiles = lucidCcStyles.tiles or "round";
          gauges = lucidCcStyles.gauges or "rings";
        };
      };
      launcher = {
        modes = lucidLauncher.modes or true;
        width = lucidLauncher.width or "standard";
        density = lucidLauncher.density or "compact";
        searchPosition = lucidLauncher.searchPosition or "bottom";
        modeBar = lucidLauncher.modeBar or true;
      };
      notifications = {
        grouped = lucidNotif.grouped or true;
        showIcons = lucidNotif.showIcons or true;
        progress = lucidNotif.progress or true;
        inlineReply = lucidNotif.inlineReply or true;
      };
      osd = {
        style = lucidOsd.style or "notch";
      };
      session = {
        layout = lucidSession.layout or "dock";
      };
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
    lucidBarStylesCfg = lucidBarCfg.styles;
    lucidCcCfg = lucidCfg.controlCenter;
    lucidCcStylesCfg = lucidCcCfg.styles;
    lucidLauncherCfg = lucidCfg.launcher;
    lucidNotifCfg = lucidCfg.notifications;
    lucidOsdCfg = lucidCfg.osd;
    lucidSessionCfg = lucidCfg.session;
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
    NIXOS_LUCID_BAR_SHAPE = lucidBarCfg.shape;
    NIXOS_LUCID_BAR_POSITION = lucidBarCfg.position;
    NIXOS_LUCID_BAR_TOP_MARGIN = toString lucidBarCfg.topMargin;
    NIXOS_LUCID_BAR_SIDE_MARGIN = toString lucidBarCfg.sideMargin;
    NIXOS_LUCID_BAR_SPACING = toString lucidBarCfg.spacing;
    NIXOS_LUCID_BAR_NOTCH_FLARE = toString lucidBarCfg.notchFlare;
    NIXOS_LUCID_BAR_FULL_CORNER = toString lucidBarCfg.fullCorner;
    NIXOS_LUCID_BAR_HOVER_GROW = toString lucidBarCfg.hoverGrow;
    NIXOS_LUCID_BAR_CONTENT_SCALE = builtins.toJSON lucidBarCfg.contentScale;
    NIXOS_LUCID_BAR_JOINED_GROUPS = builtins.toJSON lucidBarCfg.joinedGroups;
    NIXOS_LUCID_BAR_JOIN_DIVIDERS = boolFlag lucidBarCfg.joinDividers;
    NIXOS_LUCID_BAR_POPUP_NOTCHED = boolFlag lucidBarCfg.popupNotched;
    NIXOS_LUCID_BAR_POPUP_GAP = toString lucidBarCfg.popupGap;
    NIXOS_LUCID_BAR_STYLE_CLOCK = lucidBarStylesCfg.clock;
    NIXOS_LUCID_BAR_STYLE_TRAY = lucidBarStylesCfg.tray;
    NIXOS_LUCID_BAR_STYLE_NOTIFICATIONS = lucidBarStylesCfg.notifications;
    NIXOS_LUCID_BAR_STYLE_WORKSPACES = lucidBarStylesCfg.workspaces;
    NIXOS_LUCID_CC_LAYOUT = lucidCcCfg.layout;
    NIXOS_LUCID_CC_CARD_BEHIND_BLOCKS = boolFlag lucidCcCfg.cardBehindBlocks;
    NIXOS_LUCID_CC_STYLE_SLIDERS = lucidCcStylesCfg.sliders;
    NIXOS_LUCID_CC_STYLE_BIG_TILES = lucidCcStylesCfg.bigTiles;
    NIXOS_LUCID_CC_STYLE_TILES = lucidCcStylesCfg.tiles;
    NIXOS_LUCID_CC_STYLE_GAUGES = lucidCcStylesCfg.gauges;
    NIXOS_LUCID_LAUNCHER_MODES = boolFlag lucidLauncherCfg.modes;
    NIXOS_LUCID_LAUNCHER_WIDTH = lucidLauncherCfg.width;
    NIXOS_LUCID_LAUNCHER_DENSITY = lucidLauncherCfg.density;
    NIXOS_LUCID_LAUNCHER_SEARCH_POSITION = lucidLauncherCfg.searchPosition;
    NIXOS_LUCID_LAUNCHER_MODE_BAR = boolFlag lucidLauncherCfg.modeBar;
    NIXOS_LUCID_NOTIFICATIONS_GROUPED = boolFlag lucidNotifCfg.grouped;
    NIXOS_LUCID_NOTIFICATIONS_SHOW_ICONS = boolFlag lucidNotifCfg.showIcons;
    NIXOS_LUCID_NOTIFICATIONS_PROGRESS = boolFlag lucidNotifCfg.progress;
    NIXOS_LUCID_NOTIFICATIONS_INLINE_REPLY = boolFlag lucidNotifCfg.inlineReply;
    NIXOS_LUCID_OSD_STYLE = lucidOsdCfg.style;
    NIXOS_LUCID_SESSION_LAYOUT = lucidSessionCfg.layout;
    NIXOS_LUCID_OVERVIEW_AND_SESSION = boolFlag lucidCfg.overviewAndSession;
    NIXOS_LUCID_WIDGETS = builtins.toJSON lucidCfg.widgets;
  };
}
