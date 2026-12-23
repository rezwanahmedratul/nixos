{
  lib,
  pkgs,
  checkLib,
}: let
  inherit (checkLib) vmCfg physicalCfg mkHostOverride failedMessages pkgNamesOf hasPkgPrefixIn;

  vmHm = vmCfg.home-manager.users.${vmCfg.nixos.user};
  vmEnv = vmHm.desktop.shellEnv;

  fireflyHm = physicalCfg.home-manager.users.${physicalCfg.nixos.user};
  fireflyEnv = fireflyHm.desktop.shellEnv;
  defaultVars = import ../../hosts/default/variables.nix;

  # Clean style must export clean shellStyle even when nested lucid options are set.
  cleanWithLucidOverridesCfg =
    (mkHostOverride [
      {
        nixos.shellStyle = "clean";
        nixos.lucid.bar.shape = "notches";
        nixos.lucid.controlCenter.layout = "wide";
      }
    ]).config;
  cleanWithLucidOverridesEnv = cleanWithLucidOverridesCfg.home-manager.users.${cleanWithLucidOverridesCfg.nixos.user}.desktop.shellEnv;

  # Full lucid configuration exercising every nested option + widget-specific freeform attrs.
  lucidCfg =
    (mkHostOverride [
      {
        nixos.shellStyle = "lucid";
        nixos.lucid = {
          font = "Inter";
          jellyMotion = false;
          expressiveShapes = true;
          glassEnable = true;
          glassOpacity = 0.72;
          bar = {
            shape = "notches";
            position = "bottom";
            topMargin = 12;
            sideMargin = 20;
            spacing = 6;
            notchFlare = 16;
            fullCorner = 12;
            hoverGrow = 4;
            contentScale = 1.1;
            joinedGroups = [
              ["wifi" "bluetooth" "audio"]
              ["clock" "indicators"]
            ];
            joinDividers = false;
            popupNotched = true;
            popupGap = 4;
            styles = {
              clock = "stacked";
              tray = "collapsed";
              notifications = "dot";
              workspaces = "numbers";
            };
          };
          controlCenter = {
            layout = "two-columns";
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
            width = "wide";
            density = "comfortable";
            searchPosition = "top";
            modeBar = false;
          };
          notifications = {
            grouped = false;
            showIcons = false;
            progress = false;
            inlineReply = false;
          };
          osd = {
            style = "pill";
          };
          session = {
            layout = "list";
          };
          overviewAndSession = false;
          widgets = [
            {
              type = "clock";
              variant = "compact";
              anchor = "top-left";
              offsetX = 24;
              offsetY = 32;
            }
            {
              type = "shortcuts";
              anchor = "bottom-right";
              shortcuts = [
                {
                  label = "Files";
                  icon = "folder";
                  exec = "xdg-open ~";
                }
              ];
            }
          ];
        };
      }
    ]).config;
  lucidFailed = failedMessages lucidCfg;
  lucidEnv = lucidCfg.home-manager.users.${lucidCfg.nixos.user}.desktop.shellEnv;
  lucidDrv = builtins.unsafeDiscardStringContext lucidCfg.system.build.toplevel.drvPath;
  lucidJoined = builtins.fromJSON lucidEnv.NIXOS_LUCID_BAR_JOINED_GROUPS;
  lucidWidgets = builtins.fromJSON lucidEnv.NIXOS_LUCID_WIDGETS;

  # Excluded widget types (e.g. media, lyrics, cava) must be rejected at eval time.
  badWidgetEval = builtins.tryEval (
    let
      badCfg =
        (mkHostOverride [
          {
            nixos.shellStyle = "lucid";
            nixos.lucid.widgets = [
              {type = "media";}
            ];
          }
        ]).config;
    in
      builtins.toJSON badCfg.nixos.lucid.widgets
  );

  # Removed legacy palette option must not exist in schema.
  hasPaletteOption = vmCfg.nixos.lucid ? palette;
  hasLegacyCcOption = vmCfg.nixos.lucid ? controlCenterLayout;
  hasLegacyNotchOption = vmCfg.nixos.lucid ? notchOsd;

  # Lucid host using Google Sans Flex installs the font package; clean/Inter do not.
  lucidGoogleFontCfg =
    (mkHostOverride [
      {
        nixos.shellStyle = "lucid";
        nixos.lucid.font = "Google Sans Flex";
      }
    ]).config;
  vmFontNames = pkgNamesOf vmCfg.fonts.packages;
  lucidInterFontNames = pkgNamesOf lucidCfg.fonts.packages;
  lucidGoogleFontNames = pkgNamesOf lucidGoogleFontCfg.fonts.packages;

  # Verify bar (topbar.nix) boundary remains intact alongside lucid.bar.
  topbarOwnedKeys = [
    "NIXOS_BAR_HEIGHT"
    "NIXOS_BAR_CLOCK_24H"
    "NIXOS_BAR_WORKSPACE_STYLE"
    "NIXOS_BAR_SHOW_LAUNCHER"
    "NIXOS_BAR_SHOW_WORKSPACES"
    "NIXOS_BAR_SHOW_CLOCK"
    "NIXOS_BAR_SHOW_INDICATORS"
    "NIXOS_BAR_SHOW_TRAY"
    "NIXOS_BAR_SHOW_NOTIFICATIONS"
    "NIXOS_BAR_SHOW_TODO"
    "NIXOS_BAR_SHOW_WIFI"
    "NIXOS_BAR_SHOW_BLUETOOTH"
    "NIXOS_BAR_SHOW_AUDIO"
    "NIXOS_BAR_SHOW_BATTERY"
    "NIXOS_BAR_SHOW_CONTROL_CENTER"
  ];
in {
  eval-shell-style = assert lib.assertMsg (!hasPaletteOption) "lucid.palette must be retired (matugen-only)";
  assert lib.assertMsg (!hasLegacyCcOption) "legacy lucid.controlCenterLayout must be removed";
  assert lib.assertMsg (!hasLegacyNotchOption) "legacy lucid.notchOsd must be removed";
  assert lib.assertMsg (vmCfg.nixos.shellStyle == "clean") "vm default shellStyle must be clean";
  assert lib.assertMsg (vmEnv.NIXOS_SHELL_STYLE == "clean") "vm NIXOS_SHELL_STYLE must be clean";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_FONT == "Google Sans Flex") "default NIXOS_LUCID_FONT mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_GLASS_OPACITY == "0.85") "default NIXOS_LUCID_GLASS_OPACITY mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_SHAPE == "islands") "default NIXOS_LUCID_BAR_SHAPE mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_POSITION == "top") "default NIXOS_LUCID_BAR_POSITION mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_TOP_MARGIN == "10") "default NIXOS_LUCID_BAR_TOP_MARGIN mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_STYLE_WORKSPACES == "inherit") "default workspaces style must be inherit";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_CC_LAYOUT == "column") "default NIXOS_LUCID_CC_LAYOUT mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_JOINED_GROUPS == "[]") "default NIXOS_LUCID_BAR_JOINED_GROUPS mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_WIDGETS == "[]") "default NIXOS_LUCID_WIDGETS mismatch";
  assert lib.assertMsg (defaultVars.shellStyle == "clean") "hosts/default/variables.nix must default to clean";
  assert lib.assertMsg (physicalCfg.nixos.shellStyle == "lucid") "firefly showcase shellStyle must be lucid";
  assert lib.assertMsg (fireflyEnv.NIXOS_SHELL_STYLE == "lucid") "firefly NIXOS_SHELL_STYLE must be lucid";
  assert lib.assertMsg (fireflyEnv.NIXOS_LUCID_CC_LAYOUT == "column") "firefly CC layout must be column";
  assert lib.assertMsg (cleanWithLucidOverridesEnv.NIXOS_SHELL_STYLE == "clean") "cleanWithLucidOverrides style must be clean";
  assert lib.assertMsg (lucidFailed == []) "lucid config failed assertions: ${lib.concatStringsSep "; " lucidFailed}";
  assert lib.assertMsg (lucidEnv.NIXOS_SHELL_STYLE == "lucid") "lucid NIXOS_SHELL_STYLE must be lucid";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_FONT == "Inter") "lucid NIXOS_LUCID_FONT mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_JELLY_MOTION == "0") "lucid NIXOS_LUCID_JELLY_MOTION mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_EXPRESSIVE_SHAPES == "1") "lucid NIXOS_LUCID_EXPRESSIVE_SHAPES mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_GLASS_ENABLE == "1") "lucid NIXOS_LUCID_GLASS_ENABLE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_GLASS_OPACITY == "0.72") "lucid NIXOS_LUCID_GLASS_OPACITY mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_SHAPE == "notches") "lucid NIXOS_LUCID_BAR_SHAPE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_POSITION == "bottom") "lucid NIXOS_LUCID_BAR_POSITION mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_TOP_MARGIN == "12") "lucid NIXOS_LUCID_BAR_TOP_MARGIN mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_SIDE_MARGIN == "20") "lucid NIXOS_LUCID_BAR_SIDE_MARGIN mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_SPACING == "6") "lucid NIXOS_LUCID_BAR_SPACING mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_NOTCH_FLARE == "16") "lucid NIXOS_LUCID_BAR_NOTCH_FLARE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_FULL_CORNER == "12") "lucid NIXOS_LUCID_BAR_FULL_CORNER mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_HOVER_GROW == "4") "lucid NIXOS_LUCID_BAR_HOVER_GROW mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_CONTENT_SCALE == "1.1") "lucid NIXOS_LUCID_BAR_CONTENT_SCALE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_JOIN_DIVIDERS == "0") "lucid NIXOS_LUCID_BAR_JOIN_DIVIDERS mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_POPUP_NOTCHED == "1") "lucid NIXOS_LUCID_BAR_POPUP_NOTCHED mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_POPUP_GAP == "4") "lucid NIXOS_LUCID_BAR_POPUP_GAP mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_STYLE_CLOCK == "stacked") "lucid clock style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_STYLE_TRAY == "collapsed") "lucid tray style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_STYLE_NOTIFICATIONS == "dot") "lucid notifications style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_STYLE_WORKSPACES == "numbers") "lucid workspaces style mismatch";
  assert lib.assertMsg (lucidJoined == [["wifi" "bluetooth" "audio"] ["clock" "indicators"]]) "lucid joinedGroups JSON mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_LAYOUT == "two-columns") "lucid CC layout mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_CARD_BEHIND_BLOCKS == "0") "lucid CC cardBehindBlocks mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_STYLE_SLIDERS == "wavy") "lucid CC sliders style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_STYLE_BIG_TILES == "outline") "lucid CC bigTiles style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_STYLE_TILES == "shapes") "lucid CC tiles style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CC_STYLE_GAUGES == "dial") "lucid CC gauges style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_MODES == "1") "lucid launcher modes mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_WIDTH == "wide") "lucid launcher width mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_DENSITY == "comfortable") "lucid launcher density mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_SEARCH_POSITION == "top") "lucid launcher searchPosition mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_MODE_BAR == "0") "lucid launcher modeBar mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_NOTIFICATIONS_GROUPED == "0") "lucid notifications grouped mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_NOTIFICATIONS_SHOW_ICONS == "0") "lucid notifications showIcons mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_NOTIFICATIONS_PROGRESS == "0") "lucid notifications progress mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_NOTIFICATIONS_INLINE_REPLY == "0") "lucid notifications inlineReply mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_OSD_STYLE == "pill") "lucid osd style mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_SESSION_LAYOUT == "list") "lucid session layout mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_OVERVIEW_AND_SESSION == "0") "lucid NIXOS_LUCID_OVERVIEW_AND_SESSION mismatch";
  assert lib.assertMsg (builtins.length lucidWidgets == 2) "lucid widgets count mismatch";
  assert lib.assertMsg ((builtins.elemAt lucidWidgets 0).type == "clock" && (builtins.elemAt lucidWidgets 0).offsetX == 24) "clock widget mismatch";
  assert lib.assertMsg ((builtins.elemAt lucidWidgets 1).type == "shortcuts" && (builtins.elemAt (builtins.elemAt lucidWidgets 1).shortcuts 0).label == "Files") "shortcuts widget freeform attr mismatch";
  assert lib.assertMsg (!badWidgetEval.success) "excluded widget type 'media' must fail evaluation";
  assert lib.assertMsg (!(hasPkgPrefixIn "google-sans-flex" vmFontNames)) "clean style must not install google-sans-flex font";
  assert lib.assertMsg (!(hasPkgPrefixIn "google-sans-flex" lucidInterFontNames)) "lucid with Inter must not install google-sans-flex font";
  assert lib.assertMsg (hasPkgPrefixIn "google-sans-flex" lucidGoogleFontNames) "lucid with Google Sans Flex must install google-sans-flex font";
  assert lib.assertMsg (lib.all (k: lucidEnv ? ${k}) topbarOwnedKeys) "topbar.nix env keys must remain exported in lucid mode";
    pkgs.runCommand "eval-shell-style" {} ''
      printf '%s\n' ${lib.escapeShellArg lucidDrv} > $out
    '';
}
