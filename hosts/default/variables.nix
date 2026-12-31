# Host variables template (consumed by hosts/default/default.nix).
{
  # ── Identity & Locale ───────────────────────────────────────────────────────
  host = "myhost";
  user = "ratul";
  userFullName = "Rezwan Ahmed Ratul";
  timeZone = "Asia/Dhaka";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = "Rezwan Ahmed Ratul";
  gitEmail = "rezwanahmedratul007@gmail.com";

  # ── System Defaults ─────────────────────────────────────────────────────────
  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  # "tlp" has zero resident daemon; "ppd" is a small C daemon with shell UI switching.
  powerBackend = "tlp";

  # Optional cap on Nix build parallelism (null uses Nix defaults).
  nixMaxJobs = null;
  nixCores = null;

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = true;
  fprintTuiEnable = true;
  faceAuthEnable = false;
  faceAuthDevicePath = "/dev/video2"; # prefer a stable /dev/v4l/by-path/... symlink
  faceAuthSudoPolkitEnable = true;
  # Set to true after creating /var/lib/sops-nix/key.txt, .sops.yaml, secrets/secrets.yaml,
  # and uncommenting sops.defaultSopsFile in default.nix.
  githubAccessTokenEnable = false;
  # Set to true after adding `wallhaven_api_key` to secrets/secrets.yaml.
  wallhavenApiKeyEnable = false;
  idleEnable = true;

  # Login Screen (SDDM) & Lockscreen (qylock)
  loginEnable = true;
  loginTheme = "material-you-dark"; # any directory under qylock's themes/
  loginThemeOptions = {}; # optional per-theme tweaks (e.g. clockwork.orbital, terraria, Genshin, osu)

  # ── Top Bar (strictly declarative) ──────────────────────────────────────────
  bar = {
    # Layout & Geometry
    height = 38;
    clock24h = false;
    topMargin = 0;
    sideMargin = 4;
    spacing = 3;
    contentScale = 1.0; # 0.75 – 1.5
    popupGap = 8;

    # Grouping & Styles (read-only at runtime)
    joinedGroups = [
      ["wifi" "bluetooth" "brightness" "audio" "battery"]
    ];
    clockActions = ["screenshot" "ocr" "record" "warp" "stayAwake" "lidGuard"];

    styles = {
      clock = "inline"; # "accent" | "inline" | "stacked"
      tray = "icons"; # "icons" | "collapsed"
      notifications = "dot"; # "dot" | "badge"
    };

    # Item Visibility
    show = {
      # Left
      launcher = true;
      workspaces = true;

      # Center
      clockActions = true;
      clock = true;
      updates = true;
      weather = true; # hidden until WeatherService has data

      # Right (utility & notifications)
      indicators = true;
      tray = true;
      notifications = true;
      todo = false;

      # Right (Status Group: left-click flyout, right-click quick-toggle; brightness opens Control Center)
      wifi = true;
      bluetooth = true;
      brightness = true; # hidden when BrightnessService has no backlight device
      audio = true;
      battery = true;
    };
  };

  # ── Weather ─────────────────────────────────────────────────────────────────
  weather = {
    city = ""; # empty uses IP geolocation
    fahrenheit = false;
    intervalMin = 15;
  };

  # ── Theme Engine (scheme/transparency/transition declarative; wallpaper & mode stay live) ─
  theme = {
    mode = "dark"; # initial seed ("dark" | "light"); mutable at runtime
    scheme = "tonal-spot"; # "tonal-spot" | "vibrant" | "expressive" | "fidelity" | "content" | "neutral" | "monochrome" | "rainbow" | "fruit-salad"
    transparencyEnabled = true;
    transitionKind = "slanted"; # "slanted" | "crossfade" | "instant"
  };

  # ── Desktop Shell (strictly declarative) ────────────────────────────────────
  desktopShell = {
    font = "Google Sans Flex"; # "Google Sans Flex" | "Inter"
    reduceMotion = false;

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
      provider = "quickshell"; # "quickshell" | "vicinae"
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
  abDownloadManagerEnable = false;
  altersendEnable = false;
  t3codeEnable = false;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # ── Services ────────────────────────────────────────────────────────────────
  opensshEnable = false;
  cloudflareWarpEnable = true;
  dockerEnable = false;
  kdeconnectEnable = false;
  modemManagerEnable = false;
  crashWatchEnable = false;
  avahiEnable = false;
  gvfsEnable = false;
  udisks2Enable = false;
  smartdEnable = false;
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
