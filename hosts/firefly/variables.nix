{
  # Identity & locale
  host = "firefly";
  user = "ratul";
  timeZone = "UTC";
  consoleKeyMap = "us";

  # Optional Git identity (null to skip)
  gitUsername = "Rezwan Ahmed Ratul";
  gitEmail = "rezwanahmedratul007@gmail.com";

  # Power manager: "ppd" | "tlp" | "auto-cpufreq" | "none"
  powerBackend = "auto-cpufreq";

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
  hyprTouchpadEnable = true;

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
