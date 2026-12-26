{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) vmCfg physicalCfg mkHostOverride failedMessages pkgNamesOf hasPkgPrefixIn;

  vmHm = vmCfg.home-manager.users.${vmCfg.nixos.user};
  vmEnv = vmHm.desktop.shellEnv;
  vmStyle = builtins.fromJSON vmEnv.NIXOS_SHELL_STYLE_JSON;
  vmDefaults = builtins.fromJSON vmEnv.NIXOS_SHELL_DEFAULTS_JSON;

  fireflyHm = physicalCfg.home-manager.users.${physicalCfg.nixos.user};
  fireflyEnv = fireflyHm.desktop.shellEnv;
  fireflyStyle = builtins.fromJSON fireflyEnv.NIXOS_SHELL_STYLE_JSON;
  fireflyDefaults = builtins.fromJSON fireflyEnv.NIXOS_SHELL_DEFAULTS_JSON;
  defaultVars = import ../../hosts/default/variables.nix;

  # Custom desktopShell configuration exercising every kept nested option.
  customCfg =
    (mkHostOverride [
      {
        nixos.bar = {
          topMargin = 2;
          sideMargin = 12;
          spacing = 6;
          contentScale = 1.1;
          popupGap = 4;
          joinedGroups = [
            ["wifi" "bluetooth" "audio"]
            ["battery"]
          ];
          clockActions = [
            "lidGuard"
            "screenshot"
          ];
          styles = {
            clock = "stacked";
            tray = "collapsed";
            notifications = "badge";
          };
          show.clockActions = false;
          show.updates = false;
        };
        nixos.desktopShell = {
          font = "Inter";
          reduceMotion = true;
          controlCenter = {
            layout = "wide";
            cardBehindBlocks = false;
            styles = {
              sliders = "wavy";
              bigTiles = "outline";
              tiles = "shapes";
              gauges = "dial";
            };
          };
          launcher = {
            modes = true;
            width = "compact";
            density = "comfortable";
            searchPosition = "top";
            modeBar = true;
          };
          notifications = {
            showIcons = false;
            progress = true;
            inlineReply = false;
          };
        };
      }
    ]).config;
  customFailed = failedMessages customCfg;
  customEnv = customCfg.home-manager.users.${customCfg.nixos.user}.desktop.shellEnv;
  customStyle = builtins.fromJSON customEnv.NIXOS_SHELL_STYLE_JSON;
  customDefaults = builtins.fromJSON customEnv.NIXOS_SHELL_DEFAULTS_JSON;
  customDrv = builtins.unsafeDiscardStringContext customCfg.system.build.toplevel.drvPath;

  expectedCustomStyle = {
    font = "Inter";
    reduceMotion = true;
    themeMode = "dark";
    themeScheme = "tonal-spot";
    themeTransparencyEnabled = true;
    themeTransitionKind = "slanted";
    barTopMargin = 2;
    barSideMargin = 12;
    barSpacing = 6;
    barContentScale = 1.1;
    barPopupGap = 4;
    barJoinedGroups = [
      ["wifi" "bluetooth" "audio"]
      ["battery"]
    ];
    barClockActions = [
      "lidGuard"
      "screenshot"
    ];
    barStyleClock = "stacked";
    barStyleTray = "collapsed";
    barStyleNotifications = "badge";
    ccLayout = "wide";
    ccCardBehindBlocks = false;
    ccStyleSliders = "wavy";
    ccStyleBigTiles = "outline";
    ccStyleTiles = "shapes";
    ccStyleGauges = "dial";
    launcherProvider = "quickshell";
    launcherModes = true;
    launcherWidth = "compact";
    launcherDensity = "comfortable";
    launcherSearchPosition = "top";
    launcherModeBar = true;
    notificationsShowIcons = false;
    notificationsProgress = true;
    notificationsInlineReply = false;
    nightLightEnabled = false;
    nightLightTemp = 4000;
    nightLightDayTemp = 6500;
    warpEnabled = false;
  };

  # Removed options must not exist in schema.
  hasShellStyle = vmCfg.nixos ? shellStyle;
  hasLucid = vmCfg.nixos ? lucid;
  hasWorkspaceStyle = vmCfg.nixos.bar ? workspaceStyle;
  hasShowControlCenter = vmCfg.nixos.bar.show ? controlCenter;

  # Font check: google-sans-flex is installed iff desktopShell.font == "Google Sans Flex".
  googleFontNames = pkgNamesOf physicalCfg.fonts.packages;
  interFontNames = pkgNamesOf customCfg.fonts.packages;

  # Legacy per-key env vars must be replaced by JSON payloads.
  removedEnvKeys = [
    "NIXOS_SHELL_STYLE"
    "NIXOS_SHELL_FONT"
    "NIXOS_BAR_HEIGHT"
    "NIXOS_BAR_SHOW_WEATHER"
    "NIXOS_BAR_WORKSPACE_STYLE"
    "NIXOS_BAR_SHOW_CONTROL_CENTER"
  ];
in {
  eval-shell-style =
    assert lib.assertMsg (!hasShellStyle) "nixos.shellStyle must be removed";
    assert lib.assertMsg (!hasLucid) "nixos.lucid must be removed";
    assert lib.assertMsg (!hasWorkspaceStyle) "nixos.bar.workspaceStyle must be removed";
    assert lib.assertMsg (!hasShowControlCenter) "nixos.bar.show.controlCenter must be removed";
    assert lib.assertMsg (lib.all (k: !(vmEnv ? ${k})) removedEnvKeys) "legacy per-key shell/bar env vars must not be exported";
    assert lib.assertMsg (vmEnv ? NIXOS_SHELL_PATH) "NIXOS_SHELL_PATH must remain exported";
    assert lib.assertMsg (defaultVars ? desktopShell && !(defaultVars ? shellStyle) && !(defaultVars ? lucid)) "hosts/default/variables.nix must use desktopShell only";
    assert lib.assertMsg (defaultVars.bar.show.weather or false) "hosts/default/variables.nix must enable bar.show.weather";
    assert lib.assertMsg (defaultVars.bar.show.clockActions or false) "hosts/default/variables.nix must enable bar.show.clockActions";
    assert lib.assertMsg (defaultVars.bar.show.updates or false) "hosts/default/variables.nix must enable bar.show.updates";
    assert lib.assertMsg ((defaultVars.bar.clockActions or []) == ["screenshot" "ocr" "record" "warp" "lidGuard"]) "hosts/default/variables.nix clockActions default mismatch";
    assert lib.assertMsg vmDefaults.barShowClockActions "vm barShowClockActions default must be true";
    assert lib.assertMsg vmDefaults.barShowUpdates "vm barShowUpdates default must be true";
    assert lib.assertMsg (vmStyle.barClockActions == ["screenshot" "ocr" "record" "warp" "lidGuard"]) "vm barClockActions default mismatch";
    assert lib.assertMsg (!customDefaults.barShowClockActions) "custom barShowClockActions must be false";
    assert lib.assertMsg (!customDefaults.barShowUpdates) "custom barShowUpdates must be false";
    assert lib.assertMsg (customStyle.barClockActions == ["lidGuard" "screenshot"]) "custom barClockActions reorder/filter mismatch";
    assert lib.assertMsg (!fireflyDefaults.barShowWeather) "firefly barShowWeather must be false";
    assert lib.assertMsg vmDefaults.barShowWeather "vm barShowWeather must be true";
    assert lib.assertMsg (vmStyle.font == "Google Sans Flex") "default style font mismatch";
    assert lib.assertMsg (!vmStyle.reduceMotion) "default desktopShell.reduceMotion must be false";
    assert lib.assertMsg (!fireflyStyle.reduceMotion) "firefly desktopShell.reduceMotion must be false";
    assert lib.assertMsg (customStyle.reduceMotion == true) "custom desktopShell.reduceMotion must be true";
    assert lib.assertMsg (fireflyStyle.ccLayout == "two-columns") "firefly CC layout must be two-columns";
    assert lib.assertMsg (fireflyStyle.barStyleClock == "inline") "firefly clock style must be inline";
    assert lib.assertMsg (customFailed == []) "custom desktopShell config failed assertions: ${lib.concatStringsSep "; " customFailed}";
    assert lib.assertMsg (customStyle == expectedCustomStyle) "custom NIXOS_SHELL_STYLE_JSON mismatch";
    assert lib.assertMsg (customDefaults ? barHeight && customDefaults ? blurEnabled) "custom NIXOS_SHELL_DEFAULTS_JSON missing expected keys";
    assert lib.assertMsg (hasPkgPrefixIn "google-sans-flex" googleFontNames) "Google Sans Flex desktopShell.font must install google-sans-flex";
    assert lib.assertMsg (!(hasPkgPrefixIn "google-sans-flex" interFontNames)) "Inter desktopShell.font must not install google-sans-flex";
      pkgs.runCommand "eval-shell-style" {} ''
        printf '%s\n' ${lib.escapeShellArg customDrv} > $out
      '';
}
