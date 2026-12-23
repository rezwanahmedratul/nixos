{
  # Identity & locale
  host = "firefly";
  user = "ratul";
  userFullName = "Rezwan Ahmed Ratul";
  timeZone = "Asia/Dhaka";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = "Rezwan Ahmed Ratul";
  gitEmail = "rezwanahmedratul007@gmail.com";

  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = "auto-cpufreq";

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = true;
  idleEnable = true;

  # Login Screen (SDDM) & Lockscreen (qylock)
  loginEnable = true;
  loginTheme = "field"; # any directory under qylock's themes/
  loginThemeOptions = {}; # optional per-theme tweaks (e.g. clockwork.orbital, terraria, Genshin, osu)

  # Desktop Shell style: "clean" | "lucid"
  shellStyle = "lucid";

  # Lucid style toggles (only active when shellStyle = "lucid"; hard-gated from settings.json)
  lucid = {
    font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
    jellyMotion = true;
    expressiveShapes = true;
    glassEnable = true;
    glassOpacity = 0.78;
    bar = {
      shape = "islands"; # "islands" | "notches" | "full"
      position = "top"; # "top" | "bottom"
      topMargin = 10;
      sideMargin = 16;
      spacing = 8;
      notchFlare = 14;
      fullCorner = 0;
      hoverGrow = 3;
      contentScale = 1.0;
      joinedGroups = [
        ["wifi" "bluetooth" "audio"]
      ];
      joinDividers = true;
      popupNotched = false;
      popupGap = 8;
      styles = {
        clock = "accent"; # "accent" | "inline" | "stacked"
        tray = "icons"; # "icons" | "collapsed"
        notifications = "badge"; # "dot" | "badge"
        workspaces = "shapes"; # "inherit" | "shapes" | "numbers"
      };
    };
    controlCenter = {
      layout = "column"; # "classic" | "column" | "two-columns" | "wide"
      cardBehindBlocks = true;
      styles = {
        sliders = "bold"; # "bold" | "plain" | "thin" | "wavy"
        bigTiles = "pill"; # "pill" | "shapes" | "compact" | "outline"
        tiles = "round"; # "round" | "shapes" | "icons" | "square"
        gauges = "rings"; # "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
      };
    };
    launcher = {
      modes = true;
      width = "standard"; # "compact" | "standard" | "wide"
      density = "compact"; # "compact" | "comfortable"
      searchPosition = "bottom"; # "top" | "bottom"
      modeBar = true;
    };
    notifications = {
      grouped = true;
      showIcons = true;
      progress = true;
      inlineReply = true;
    };
    osd = {
      style = "notch"; # "notch" | "pill"
    };
    session = {
      layout = "dock"; # "dock" | "grid" | "list"
    };
    overviewAndSession = true;
    widgets = [
      {
        type = "clock";
        variant = "dial";
        anchor = "bottom-left";
        offsetX = 24;
        offsetY = -360;
      }
      {
        type = "calendar";
        anchor = "bottom-left";
        offsetX = 24;
        offsetY = -120;
      }
      {
        type = "weather";
        anchor = "bottom-left";
        offsetX = 24;
        offsetY = -24;
      }
      {
        type = "battery";
        anchor = "top-right";
        offsetX = -24;
        offsetY = 64;
      }
      {
        type = "system";
        variant = "both";
        anchor = "top-right";
        offsetX = -24;
        offsetY = 172;
      }
      {
        type = "todo";
        anchor = "bottom-right";
        offsetX = -24;
        offsetY = -24;
      }
    ];
  };

  # Hyprland settings
  monitors = ["eDP-1, 1920x1200@60, 0x0, 1.20"];
  keyboardLayout = "us";
  keyboardVariant = "";
  hyprBlurEnable = true;
  hyprShadowEnable = false;
  hyprAnimationsEnable = true;
  hyprTouchpadEnable = true;
  hyprGapsIn = 1;
  hyprGapsOut = 0;
  hyprBorderSize = 0;
  hyprRounding = 12;

  # Opt-in applications
  antigravityEnable = true;
  vscodeEnable = true;
  libreofficeEnable = true;
  telegramEnable = true;
  localsendEnable = true;
  obsStudioEnable = false;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # Services
  opensshEnable = false;
  cloudflareWarpEnable = true;
  omnirouteEnable = false;
  printingEnable = false;
  steamEnable = false;
  virtManagerEnable = false;
  nfsEnable = false;
  syncthingEnable = false;
  thunarEnable = false;

  # Flatpak
  flatpakEnable = true;
  flatpakPackages = [
    "com.rustdesk.RustDesk"
  ];
}
