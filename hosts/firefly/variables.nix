{
  # Identity & locale
  host = "firefly";
  user = "ratul";
  timeZone = "Asia/Dhaka";
  hostId = "5ab03f50";

  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = "auto-cpufreq";

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = true;
  idleEnable = true;

  # Hyprland settings
  monitors = ["eDP-1, 1920x1200@60, 0x0, 1.20"];
  hyprBlurEnable = true;
  hyprShadowEnable = true;
  hyprAnimationsEnable = true;
  hyprTouchpadEnable = true;

  # Login screen (SilentSDDM)
  loginBlur = 15;
  loginBrightness = -0.15;
  loginEnableAnimations = true;

  # Opt-in applications
  antigravityEnable = true;
  vscodeEnable = true;
  libreofficeEnable = false;
  telegramEnable = true;
  localsendEnable = false;
  obsStudioEnable = false;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # Services
  cloudflareWarpEnable = true;
  omnirouteEnable = false;
  printingEnable = false;
  steamEnable = false;
  virtManagerEnable = true;
  nfsEnable = false;
  syncthingEnable = false;
  thunarEnable = false;

  # Flatpak
  flatpakEnable = true;
  flatpakPackages = [
    "com.rustdesk.RustDesk"
  ];
}
