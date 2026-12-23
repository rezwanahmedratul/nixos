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
  loginTheme = "material-you-dark"; # any directory under qylock's themes/
  loginThemeOptions = {}; # optional per-theme tweaks (e.g. clockwork.orbital, terraria, Genshin, osu)

  # Hyprland settings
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
