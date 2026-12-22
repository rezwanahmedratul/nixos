{
  # Identity & locale
  host = "change-me";
  user = "change-me";
  timeZone = "UTC";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = null;
  gitEmail = null;

  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = "none";

  # Default terminal: "alacritty" | "kitty" | "ghostty"
  defaultTerminal = "alacritty";

  # Security & idle
  fingerprintEnable = false;
  idleEnable = false;

  # Hyprland settings
  monitors = [", preferred, auto, 1"];
  keyboardLayout = "us";
  keyboardVariant = "";
  hyprBlurEnable = false;
  hyprShadowEnable = false;
  hyprAnimationsEnable = true;
  hyprTouchpadEnable = false;

  # Opt-in applications
  antigravityEnable = false;
  vscodeEnable = false;
  libreofficeEnable = false;
  telegramEnable = false;
  localsendEnable = false;
  obsStudioEnable = false;

  # AI CLIs (via llm-agents)
  claudeCodeEnable = false;
  openCodeEnable = false;
  geminiCliEnable = false;

  # Services
  opensshEnable = false;
  cloudflareWarpEnable = false;
  omnirouteEnable = false;
  printingEnable = false;
  steamEnable = false;
  virtManagerEnable = false;
  nfsEnable = false;
  syncthingEnable = false;
  thunarEnable = false;

  # Flatpak
  flatpakEnable = false;
  flatpakPackages = [];
}
