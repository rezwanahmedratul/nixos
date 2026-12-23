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

  # Clean style must force matugen even if lucid.palette is set to a Fixed Palette.
  cleanWithPaletteCfg =
    (mkHostOverride [
      {
        nixos.shellStyle = "clean";
        nixos.lucid.palette = "nord";
        nixos.lucid.bar.shape = "notches";
      }
    ]).config;
  cleanWithPaletteEnv = cleanWithPaletteCfg.home-manager.users.${cleanWithPaletteCfg.nixos.user}.desktop.shellEnv;

  # Full lucid configuration exercising every option + widget-specific freeform attrs.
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
          palette = "tokyo-night";
          bar = {
            shape = "notches";
            position = "bottom";
            joinedGroups = [
              ["wifi" "bluetooth" "audio"]
              ["clock" "indicators"]
            ];
          };
          controlCenterLayout = "classic";
          launcherModes = true;
          groupedNotifications = false;
          notchOsd = true;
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
  eval-shell-style = assert lib.assertMsg (vmCfg.nixos.shellStyle == "clean") "vm default shellStyle must be clean";
  assert lib.assertMsg (vmEnv.NIXOS_SHELL_STYLE == "clean") "vm NIXOS_SHELL_STYLE must be clean";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_PALETTE == "matugen") "vm default NIXOS_LUCID_PALETTE must be matugen";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_FONT == "Google Sans Flex") "default NIXOS_LUCID_FONT mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_GLASS_OPACITY == "0.85") "default NIXOS_LUCID_GLASS_OPACITY mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_SHAPE == "islands") "default NIXOS_LUCID_BAR_SHAPE mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_POSITION == "top") "default NIXOS_LUCID_BAR_POSITION mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_BAR_JOINED_GROUPS == "[]") "default NIXOS_LUCID_BAR_JOINED_GROUPS mismatch";
  assert lib.assertMsg (vmEnv.NIXOS_LUCID_WIDGETS == "[]") "default NIXOS_LUCID_WIDGETS mismatch";
  assert lib.assertMsg (physicalCfg.nixos.shellStyle == "clean") "firefly shellStyle must default to clean";
  assert lib.assertMsg (fireflyEnv.NIXOS_SHELL_STYLE == "clean") "firefly NIXOS_SHELL_STYLE must be clean";
  assert lib.assertMsg (fireflyEnv.NIXOS_LUCID_PALETTE == "matugen") "firefly NIXOS_LUCID_PALETTE must be matugen";
  assert lib.assertMsg (cleanWithPaletteEnv.NIXOS_SHELL_STYLE == "clean") "cleanWithPalette style must be clean";
  assert lib.assertMsg (cleanWithPaletteEnv.NIXOS_LUCID_PALETTE == "matugen") "clean style must force NIXOS_LUCID_PALETTE=matugen";
  assert lib.assertMsg (lucidFailed == []) "lucid config failed assertions: ${lib.concatStringsSep "; " lucidFailed}";
  assert lib.assertMsg (lucidEnv.NIXOS_SHELL_STYLE == "lucid") "lucid NIXOS_SHELL_STYLE must be lucid";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_FONT == "Inter") "lucid NIXOS_LUCID_FONT mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_JELLY_MOTION == "0") "lucid NIXOS_LUCID_JELLY_MOTION mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_EXPRESSIVE_SHAPES == "1") "lucid NIXOS_LUCID_EXPRESSIVE_SHAPES mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_GLASS_ENABLE == "1") "lucid NIXOS_LUCID_GLASS_ENABLE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_GLASS_OPACITY == "0.72") "lucid NIXOS_LUCID_GLASS_OPACITY mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_PALETTE == "tokyo-night") "lucid NIXOS_LUCID_PALETTE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_SHAPE == "notches") "lucid NIXOS_LUCID_BAR_SHAPE mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_BAR_POSITION == "bottom") "lucid NIXOS_LUCID_BAR_POSITION mismatch";
  assert lib.assertMsg (lucidJoined == [["wifi" "bluetooth" "audio"] ["clock" "indicators"]]) "lucid joinedGroups JSON mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_CONTROL_CENTER_LAYOUT == "classic") "lucid NIXOS_LUCID_CONTROL_CENTER_LAYOUT mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_LAUNCHER_MODES == "1") "lucid NIXOS_LUCID_LAUNCHER_MODES mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_GROUPED_NOTIFICATIONS == "0") "lucid NIXOS_LUCID_GROUPED_NOTIFICATIONS mismatch";
  assert lib.assertMsg (lucidEnv.NIXOS_LUCID_NOTCH_OSD == "1") "lucid NIXOS_LUCID_NOTCH_OSD mismatch";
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
