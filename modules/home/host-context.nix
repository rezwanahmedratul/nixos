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
  apps = nixos.apps or {};
  git = nixos.git or {};
  weather = nixos.weather or {};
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

    weather = {
      city = weather.city or "";
      fahrenheit = weather.fahrenheit or false;
      intervalMin = weather.intervalMin or 15;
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
      transparencyEnabled = theme.transparencyEnabled or true;
      transitionKind = theme.transitionKind or "slanted";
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
      autoSoftwareFallback = hypr.autoSoftwareFallback or true;
      touchpad.enable = (hypr.touchpad or {}).enable or true;
      gapsIn = hypr.gapsIn or 4;
      gapsOut = hypr.gapsOut or 4;
      borderSize = hypr.borderSize or 0;
      rounding = hypr.rounding or 12;
      keyboardLayout = hypr.keyboardLayout or "us";
      keyboardVariant = hypr.keyboardVariant or "";
    };

    services = {
      cloudflareWarp.enable = (nixos.services or {}).cloudflareWarp.enable or false;
      crashWatch.enable = (nixos.services or {}).crashWatch.enable or false;
      kdeconnect.enable = (nixos.services or {}).kdeconnect.enable or false;
    };

    terminal = {
      default = term.default or "alacritty";
      opacity = term.opacity or 0.92;
      alacritty.enable = (term.alacritty or {}).enable or true;
      kitty.enable = (term.kitty or {}).enable or false;
      ghostty.enable = (term.ghostty or {}).enable or false;
    };

    desktopShell =
      if hasOs
      then nixos.desktopShell
      else {};

    bar =
      if hasOs
      then nixos.bar
      else {};

    toolchains = {
      enable = (nixos.toolchains or {}).enable or false;
    };

    apps = {
      localsend.enable = (apps.localsend or {}).enable or false;
      vscode.enable = (apps.vscode or {}).enable or false;
    };
  };

  config.desktop.shellEnv = let
    hostCtx = config.desktop.host;
    hyprCfg = hostCtx.hyprland;
    barCfg = hostCtx.bar;
    barStylesCfg = barCfg.styles or {};
    barShowCfg = barCfg.show or {};
    dsCfg = hostCtx.desktopShell;
    dsCcCfg = dsCfg.controlCenter or {};
    dsCcStylesCfg = dsCcCfg.styles or {};
    dsLauncherCfg = dsCfg.launcher or {};
    dsNotifCfg = dsCfg.notifications or {};
    dsNightLightCfg = dsCfg.nightLight or {};
    writableWallpaperDir =
      if hostCtx.theme.writableWallpaperDir != null
      then hostCtx.theme.writableWallpaperDir
      else "${config.home.homeDirectory}/nixos/wallpaper";
  in {
    NIXOS_THEME_BIN = "${pkgs.nixos-theme}/bin/nixos-theme";
    NIXOS_SHELL_PATH = "${pkgs.nixos-shell}/share/nixos/shell";
    NIXOS_WALLPAPER_DIR = writableWallpaperDir;
    NIXOS_WALLHAVEN_DIR = "${config.xdg.stateHome}/nixos/${self.lib.state.subdirs.wallpapers}";
    NIXOS_WALLHAVEN_API_KEY_FILE =
      if hasOs && (((osConfig.nixos.security or {}).wallhavenApiKey or {}).enable or false)
      then osConfig.sops.secrets."wallhaven-api-key".path
      else "";
    NIXOS_FALLBACK_WALLPAPER_DIR = hostCtx.theme.wallpaperDir;
    NIXOS_POWER_BACKEND = hostCtx.power.backend;
    NIXOS_DEFAULT_TERMINAL = hostCtx.terminal.default;
    NIXOS_CURL_BIN = "${pkgs.curl}/bin/curl";
    NIXOS_QRENCODE_BIN = "${pkgs.qrencode}/bin/qrencode";
    NIXOS_ZENITY_BIN = "${pkgs.zenity}/bin/zenity";
    NIXOS_YDOTOOL_BIN = "${pkgs.ydotool}/bin/ydotool";
    NIXOS_POWERPROFILESCTL_BIN =
      if hostCtx.power.backend == "ppd"
      then "${pkgs.power-profiles-daemon}/bin/powerprofilesctl"
      else "";
    NIXOS_SHELL_STYLE_JSON = builtins.toJSON {
      font = dsCfg.font or "Google Sans Flex";
      reduceMotion = dsCfg.reduceMotion or false;
      themeMode = hostCtx.theme.mode;
      themeScheme = hostCtx.theme.scheme;
      themeTransparencyEnabled = hostCtx.theme.transparencyEnabled;
      themeTransitionKind = hostCtx.theme.transitionKind;
      barTopMargin = barCfg.topMargin or 0;
      barSideMargin = barCfg.sideMargin or 4;
      barSpacing = barCfg.spacing or 3;
      barContentScale = barCfg.contentScale or 1.0;
      barPopupGap = barCfg.popupGap or 8;
      barJoinedGroups = barCfg.joinedGroups or [["wifi" "bluetooth" "brightness" "audio" "battery"]];
      barClockActions = barCfg.clockActions or [];
      barStyleClock = barStylesCfg.clock or "inline";
      barStyleTray = barStylesCfg.tray or "icons";
      barStyleNotifications = barStylesCfg.notifications or "dot";
      ccLayout = dsCcCfg.layout or "two-columns";
      ccCardBehindBlocks = dsCcCfg.cardBehindBlocks or false;
      ccStyleSliders = dsCcStylesCfg.sliders or "thin";
      ccStyleBigTiles = dsCcStylesCfg.bigTiles or "pill";
      ccStyleTiles = dsCcStylesCfg.tiles or "round";
      ccStyleGauges = dsCcStylesCfg.gauges or "tiles";
      launcherProvider = dsLauncherCfg.provider or "quickshell";
      launcherModes = dsLauncherCfg.modes or true;
      launcherWidth = dsLauncherCfg.width or "wide";
      launcherDensity = dsLauncherCfg.density or "compact";
      launcherSearchPosition = dsLauncherCfg.searchPosition or "bottom";
      launcherModeBar = dsLauncherCfg.modeBar or false;
      notificationsShowIcons = dsNotifCfg.showIcons or true;
      notificationsProgress = dsNotifCfg.progress or false;
      notificationsInlineReply = dsNotifCfg.inlineReply or true;
      nightLightEnabled = dsNightLightCfg.enable or false;
      nightLightTemp = dsNightLightCfg.temperature or 4000;
      nightLightDayTemp = dsNightLightCfg.dayTemperature or 6500;
      warpEnabled = hostCtx.services.cloudflareWarp.enable;
    };
    NIXOS_SHELL_DEFAULTS_JSON = builtins.toJSON {
      barHeight = barCfg.height or 38;
      barClock24h = barCfg.clock24h or false;
      barShowLauncher = barShowCfg.launcher or true;
      barShowWorkspaces = barShowCfg.workspaces or true;
      barShowClockActions = barShowCfg.clockActions or true;
      barShowClock = barShowCfg.clock or true;
      barShowUpdates = barShowCfg.updates or true;
      barShowWeather = barShowCfg.weather or true;
      barShowIndicators = barShowCfg.indicators or true;
      barShowTray = barShowCfg.tray or true;
      barShowNotifications = barShowCfg.notifications or true;
      barShowTodo = barShowCfg.todo or false;
      barShowWifi = barShowCfg.wifi or true;
      barShowBluetooth = barShowCfg.bluetooth or true;
      barShowBrightness = barShowCfg.brightness or true;
      barShowAudio = barShowCfg.audio or true;
      barShowBattery = barShowCfg.battery or true;
      gapsIn = hyprCfg.gapsIn;
      gapsOut = hyprCfg.gapsOut;
      borderSize = hyprCfg.borderSize;
      rounding = hyprCfg.rounding;
      blurEnabled = hyprCfg.blur.enable;
      shadowEnabled = hyprCfg.shadow.enable;
      animationsEnabled = hyprCfg.animations.enable;
      weatherCity = hostCtx.weather.city;
      weatherFahrenheit = hostCtx.weather.fahrenheit;
      weatherIntervalMin = hostCtx.weather.intervalMin;
    };
  };
}
