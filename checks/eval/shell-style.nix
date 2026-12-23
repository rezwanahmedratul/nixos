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
  defaultTopbar = import ../../hosts/default/topbar.nix;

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
          styles = {
            clock = "stacked";
            tray = "collapsed";
            notifications = "badge";
          };
        };
        nixos.desktopShell = {
          font = "Inter";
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
  customDrv = builtins.unsafeDiscardStringContext customCfg.system.build.toplevel.drvPath;
  customJoined = builtins.fromJSON customEnv.NIXOS_SHELL_BAR_JOINED_GROUPS;

  # Removed options must not exist in schema.
  hasShellStyle = vmCfg.nixos ? shellStyle;
  hasLucid = vmCfg.nixos ? lucid;
  hasWorkspaceStyle = vmCfg.nixos.bar ? workspaceStyle;
  hasShowControlCenter = vmCfg.nixos.bar.show ? controlCenter;

  # Font check: google-sans-flex is installed iff desktopShell.font == "Google Sans Flex".
  googleFontNames = pkgNamesOf physicalCfg.fonts.packages;
  interFontNames = pkgNamesOf customCfg.fonts.packages;

  # Verify bar (topbar.nix) boundary remains intact alongside desktopShell.bar.
  topbarOwnedKeys = [
    "NIXOS_BAR_HEIGHT"
    "NIXOS_BAR_CLOCK_24H"
    "NIXOS_BAR_SHOW_LAUNCHER"
    "NIXOS_BAR_SHOW_WORKSPACES"
    "NIXOS_BAR_SHOW_CLOCK"
    "NIXOS_BAR_SHOW_WEATHER"
    "NIXOS_BAR_SHOW_INDICATORS"
    "NIXOS_BAR_SHOW_TRAY"
    "NIXOS_BAR_SHOW_NOTIFICATIONS"
    "NIXOS_BAR_SHOW_TODO"
    "NIXOS_BAR_SHOW_WIFI"
    "NIXOS_BAR_SHOW_BLUETOOTH"
    "NIXOS_BAR_SHOW_BRIGHTNESS"
    "NIXOS_BAR_SHOW_AUDIO"
    "NIXOS_BAR_SHOW_BATTERY"
  ];
in {
  eval-shell-style = assert lib.assertMsg (!hasShellStyle) "nixos.shellStyle must be removed";
  assert lib.assertMsg (!hasLucid) "nixos.lucid must be removed";
  assert lib.assertMsg (!hasWorkspaceStyle) "nixos.bar.workspaceStyle must be removed";
  assert lib.assertMsg (!hasShowControlCenter) "nixos.bar.show.controlCenter must be removed";
  assert lib.assertMsg (!(vmEnv ? NIXOS_SHELL_STYLE)) "NIXOS_SHELL_STYLE must not be exported";
  assert lib.assertMsg (!(vmEnv ? NIXOS_BAR_WORKSPACE_STYLE)) "NIXOS_BAR_WORKSPACE_STYLE must not be exported";
  assert lib.assertMsg (!(vmEnv ? NIXOS_BAR_SHOW_CONTROL_CENTER)) "NIXOS_BAR_SHOW_CONTROL_CENTER must not be exported";
  assert lib.assertMsg (defaultVars ? desktopShell && !(defaultVars ? shellStyle) && !(defaultVars ? lucid)) "hosts/default/variables.nix must use desktopShell only";
  assert lib.assertMsg (defaultTopbar.show.weather or false) "hosts/default/topbar.nix must enable show.weather";
  assert lib.assertMsg (fireflyEnv.NIXOS_BAR_SHOW_WEATHER == "1") "firefly NIXOS_BAR_SHOW_WEATHER must be 1";
  assert lib.assertMsg (vmEnv.NIXOS_BAR_SHOW_WEATHER == "1") "vm NIXOS_BAR_SHOW_WEATHER must be 1";
  assert lib.assertMsg (vmEnv.NIXOS_SHELL_FONT == "Google Sans Flex") "default NIXOS_SHELL_FONT mismatch";
  assert lib.assertMsg (fireflyEnv.NIXOS_SHELL_CC_LAYOUT == "two-columns") "firefly CC layout must be two-columns";
  assert lib.assertMsg (fireflyEnv.NIXOS_SHELL_BAR_STYLE_CLOCK == "inline") "firefly clock style must be inline";
  assert lib.assertMsg (customFailed == []) "custom desktopShell config failed assertions: ${lib.concatStringsSep "; " customFailed}";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_FONT == "Inter") "custom NIXOS_SHELL_FONT mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_TOP_MARGIN == "2") "custom NIXOS_SHELL_BAR_TOP_MARGIN mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_SIDE_MARGIN == "12") "custom NIXOS_SHELL_BAR_SIDE_MARGIN mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_SPACING == "6") "custom NIXOS_SHELL_BAR_SPACING mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_CONTENT_SCALE == "1.1") "custom NIXOS_SHELL_BAR_CONTENT_SCALE mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_POPUP_GAP == "4") "custom NIXOS_SHELL_BAR_POPUP_GAP mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_STYLE_CLOCK == "stacked") "custom clock style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_STYLE_TRAY == "collapsed") "custom tray style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_BAR_STYLE_NOTIFICATIONS == "badge") "custom notifications style mismatch";
  assert lib.assertMsg (customJoined == [["wifi" "bluetooth" "audio"] ["battery"]]) "custom joinedGroups JSON mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_LAYOUT == "wide") "custom CC layout mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_CARD_BEHIND_BLOCKS == "0") "custom CC cardBehindBlocks mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_STYLE_SLIDERS == "wavy") "custom CC sliders style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_STYLE_BIG_TILES == "outline") "custom CC bigTiles style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_STYLE_TILES == "shapes") "custom CC tiles style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_CC_STYLE_GAUGES == "dial") "custom CC gauges style mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_LAUNCHER_MODES == "1") "custom launcher modes mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_LAUNCHER_WIDTH == "compact") "custom launcher width mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_LAUNCHER_DENSITY == "comfortable") "custom launcher density mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_LAUNCHER_SEARCH_POSITION == "top") "custom launcher searchPosition mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_LAUNCHER_MODE_BAR == "1") "custom launcher modeBar mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_NOTIFICATIONS_SHOW_ICONS == "0") "custom notifications showIcons mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_NOTIFICATIONS_PROGRESS == "1") "custom notifications progress mismatch";
  assert lib.assertMsg (customEnv.NIXOS_SHELL_NOTIFICATIONS_INLINE_REPLY == "0") "custom notifications inlineReply mismatch";
  assert lib.assertMsg (hasPkgPrefixIn "google-sans-flex" googleFontNames) "Google Sans Flex desktopShell.font must install google-sans-flex";
  assert lib.assertMsg (!(hasPkgPrefixIn "google-sans-flex" interFontNames)) "Inter desktopShell.font must not install google-sans-flex";
  assert lib.assertMsg (lib.all (k: customEnv ? ${k}) topbarOwnedKeys) "topbar.nix env keys must remain exported";
    pkgs.runCommand "eval-shell-style" {} ''
      printf '%s\n' ${lib.escapeShellArg customDrv} > $out
    '';
}
