# Host variables for zbook (consumed by hosts/zbook/default.nix).
{
  # ── Identity & Locale ───────────────────────────────────────────────────────
  host = "zbook";
  user = "ratul";
  userFullName = "Rezwan Ahmed Ratul";
  timeZone = "Asia/Dhaka";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = "rezwanahmedratul";
  gitEmail = "rezwanahmedratul007@gmail.com";

  # ── System Defaults ─────────────────────────────────────────────────────────
  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  # "tlp" has zero resident daemon; "ppd" is a small C daemon with shell UI switching.
  powerBackend = "tlp";

  # Cap Nix build parallelism so heavy compiles do not thrash 16 GiB RAM/ZRAM.
  nixMaxJobs = 2;
  nixCores = 8;

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = true;
  fprintTuiEnable = true;
  faceAuthEnable = true;
  faceAuthDevicePath = "/dev/v4l/by-path/pci-0000:00:14.0-usb-0:1:1.2-video-index0";
  faceAuthSudoPolkitEnable = true;
  # Set to true after creating /var/lib/sops-nix/key.txt, .sops.yaml, and secrets/secrets.yaml.
  githubAccessTokenEnable = true;
  # Set to true after adding `wallhaven_api_key` to secrets/secrets.yaml.
  wallhavenApiKeyEnable = true;
  idleEnable = true;

  # Swap & hibernation (ZRAM priority 100 + CoW-disabled 20G btrfs swapfile priority 10).
  # Two-step activation: run `sudo ./scripts/setup-hibernation.sh` (or
  # `sudo nixos-setup-hibernation`), paste the printed resumeOffset below,
  # and set hibernationEnable = true before rebuilding.
  hibernationEnable = true;
  hibernationSizeGB = 20;
  hibernationSwapfilePath = "/swap/swapfile";
  hibernationResumeDevice = "/dev/disk/by-uuid/12cc9cc3-3f62-4502-8289-24d319724bbf";
  hibernationResumeOffset = 17048832;
  hibernationRamGB = 16;

  # Login Screen (SDDM) & Lockscreen (qylock)
  loginEnable = true;
  loginTheme = "sword"; # any directory under qylock's themes/
  loginThemeOptions = {}; # optional per-theme tweaks (e.g. clockwork.orbital, terraria, Genshin, osu)

  # ── Top Bar (strictly declarative) ──────────────────────────────────────────
  bar = {
    # Layout & Geometry
    height = 25;
    clock24h = false;
    topMargin = 0;
    sideMargin = 4;
    spacing = 2;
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
      weather = false; # hidden until WeatherService has data

      # Right (utility & notifications)
      indicators = true;
      tray = true;
      notifications = true;
      todo = false;

      # Right (Status Group: left-click flyout, right-click Control Center)
      wifi = true;
      bluetooth = true;
      brightness = true; # hidden when BrightnessService has no backlight device
      audio = true;
      battery = true;
    };
  };

  # ── Weather ─────────────────────────────────────────────────────────────────
  weather = {
    city = "Shahzadpur";
    fahrenheit = false;
    intervalMin = 15;
  };

  # ── Theme Engine (scheme/transparency/transition declarative; wallpaper & mode stay live) ─
  theme = {
    mode = "dark"; # initial seed ("dark" | "light"); mutable at runtime
    scheme = "tonal-spot"; # "tonal-spot" | "vibrant" | "expressive" | "fidelity" | "content" | "neutral" | "monochrome" | "rainbow" | "fruit-salad"
    transparencyEnabled = false;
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
        tiles = "shapes"; # "round" | "shapes" | "icons" | "square"
        gauges = "rings"; # "rings" | "bars" | "tiles" | "compact" | "graph" | "dial"
      };
    };

    launcher = {
      provider = "quickshell"; # "quickshell" | "vicinae"
      modes = true;
      width = "standard"; # "compact" | "standard" | "wide"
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

  hyprGapsIn = 1;
  hyprGapsOut = 0;
  hyprBorderSize = 0;
  hyprRounding = 12;

  # ── Applications ────────────────────────────────────────────────────────────
  antigravityEnable = true;
  vscodeEnable = true;
  libreofficeEnable = true;
  telegramEnable = true;
  localsendEnable = true;
  obsStudioEnable = false;
  abDownloadManagerEnable = true;
  altersendEnable = true;
  t3codeEnable = true;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # ── Services ────────────────────────────────────────────────────────────────
  hotspotEnable = true;
  opensshEnable = false;
  cloudflareWarpEnable = true;
  dockerEnable = false;
  kdeconnectEnable = true;
  modemManagerEnable = false;
  crashWatchEnable = false;
  avahiEnable = true;
  gvfsEnable = true;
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
