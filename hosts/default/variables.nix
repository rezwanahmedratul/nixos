# Host variables template (consumed by hosts/default/default.nix).
{
  # ── Identity & Locale ───────────────────────────────────────────────────────
  host = "firefly";
  user = "ratul";
  userFullName = "Rezwan Ahmed Ratul";
  timeZone = "Asia/Dhaka";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = "Rezwan Ahmed Ratul";
  gitEmail = "rezwanahmedratul007@gmail.com";

  # ── System Defaults ─────────────────────────────────────────────────────────
  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = "auto-cpufreq";

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = true;
  idleEnable = true;

  # Login Screen (SDDM) & Lockscreen (qylock)
  loginEnable = true;
  loginTheme = "material-you-dark"; # any directory under qylock's themes/
  loginThemeOptions = {}; # optional per-theme tweaks (e.g. clockwork.orbital, terraria, Genshin, osu)

  # ── Desktop Shell (hard-gated from settings.json) ───────────────────────────
  desktopShell = {
    font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"

    bar = {
      topMargin = 0;
      sideMargin = 4;
      spacing = 3;
      contentScale = 1.0; # 0.75 – 1.5
      popupGap = 8;
      joinedGroups = [
        ["wifi" "bluetooth" "audio" "battery"]
      ];
      styles = {
        clock = "inline"; # "accent" | "inline" | "stacked"
        tray = "icons"; # "icons" | "collapsed"
        notifications = "dot"; # "dot" | "badge"
      };
    };

    controlCenter = {
      layout = "two-columns"; # "classic" | "column" | "two-columns" | "wide"
      cardBehindBlocks = true;
      styles = {
        sliders = "thin"; # "bold" | "plain" | "thin" | "wavy"
        bigTiles = "pill"; # "pill" | "shapes" | "compact" | "outline"
        tiles = "round"; # "round" | "shapes" | "icons" | "square"
        gauges = "tiles"; # "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
      };
    };

    launcher = {
      modes = true;
      width = "wide"; # "compact" | "standard" | "wide"
      density = "compact"; # "compact" | "comfortable"
      searchPosition = "bottom"; # "top" | "bottom"
      modeBar = false;
    };

    notifications = {
      showIcons = true;
      progress = false;
      inlineReply = true;
    };
  };

  # ── Hyprland ────────────────────────────────────────────────────────────────
  monitors = ["eDP-1, 1920x1200@60, 0x0, 1.20"];
  keyboardLayout = "us";
  keyboardVariant = "";

  hyprBlurEnable = false;
  hyprShadowEnable = false;
  hyprAnimationsEnable = true;
  hyprTouchpadEnable = true;

  hyprGapsIn = 4;
  hyprGapsOut = 4;
  hyprBorderSize = 0;
  hyprRounding = 12;

  # ── Applications ────────────────────────────────────────────────────────────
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

  # ── Services ────────────────────────────────────────────────────────────────
  opensshEnable = false;
  cloudflareWarpEnable = true;
  omnirouteEnable = false;
  printingEnable = false;
  steamEnable = false;
  virtManagerEnable = false;
  nfsEnable = false;
  syncthingEnable = false;
  thunarEnable = false;

  # ── Flatpak ─────────────────────────────────────────────────────────────────
  flatpakEnable = true;
  flatpakPackages = [
    "com.rustdesk.RustDesk"
  ];
}
