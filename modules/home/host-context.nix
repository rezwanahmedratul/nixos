{
  config,
  lib,
  pkgs,
  osConfig ? null,
  ...
}: let
  hasOs = osConfig != null && osConfig ? nixos;
  nixos =
    if hasOs
    then osConfig.nixos
    else {};
  hw = nixos.hardware or {};
  hypr = nixos.hyprland or {};
  idle = nixos.idle or {};
  theme = nixos.theme or {};
  term = nixos.terminal or {};
  apps = nixos.apps or {};
  ai = apps.ai or {};
  git = nixos.git or {};
in {
  options.desktop.host = lib.mkOption {
    type = lib.types.attrs;
    internal = true;
    description = "Reactive Home Manager view of Host options (sourced from osConfig.nixos with standalone fallbacks).";
  };

  options.desktop.shellEnv = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    internal = true;
    description = "Single source of truth for Desktop Shell runtime environment variables shared by Home Manager and Hyprland startup.";
  };

  config.desktop.host = {
    host = nixos.host or "standalone";
    user = nixos.user or "ratul";
    home = {
      stateVersion = (nixos.home or {}).stateVersion or "25.11";
    };

    git = {
      userName = git.userName or null;
      userEmail = git.userEmail or null;
    };

    power = {
      backend = (nixos.power or {}).backend or "none";
    };

    hardware = {
      profile = hw.profile or "vm";
      vm = {
        softwareRender = (hw.vm or {}).softwareRender or false;
      };
      gpu = {
        noHardwareCursors = (hw.gpu or {}).noHardwareCursors or null;
      };
    };

    theme = {
      wallpaper = toString (theme.wallpaper or "${../../wallpaper}/tree.png");
      wallpaperDir = toString (theme.wallpaperDir or ../../wallpaper);
      writableWallpaperDir = theme.writableWallpaperDir or null;
      mode = theme.mode or "dark";
      scheme = theme.scheme or "tonal-spot";
    };

    idle = {
      enable = idle.enable or false;
      dimTimeout = idle.dimTimeout or 150;
      lockTimeout = idle.lockTimeout or 300;
      dpmsTimeout = idle.dpmsTimeout or 330;
      suspendTimeout = idle.suspendTimeout or 900;
    };

    hyprland = {
      monitors = hypr.monitors or [", preferred, auto, 1"];
      blur.enable = (hypr.blur or {}).enable or true;
      shadow.enable = (hypr.shadow or {}).enable or true;
      animations.enable = (hypr.animations or {}).enable or true;
      touchpad.enable = (hypr.touchpad or {}).enable or true;
      keyboardLayout = hypr.keyboardLayout or "us";
      keyboardVariant = hypr.keyboardVariant or "";
    };

    terminal = {
      default = term.default or "alacritty";
      alacritty.enable = (term.alacritty or {}).enable or true;
      kitty.enable = (term.kitty or {}).enable or false;
      ghostty.enable = (term.ghostty or {}).enable or false;
    };

    apps = {
      libreoffice.enable = (apps.libreoffice or {}).enable or false;
      telegram.enable = (apps.telegram or {}).enable or false;
      obsStudio.enable = (apps.obsStudio or {}).enable or false;
      vscode.enable = (apps.vscode or {}).enable or false;
      antigravity.enable = (apps.antigravity or {}).enable or false;
      ai = {
        claudeCode.enable = (ai.claudeCode or {}).enable or false;
        openCode.enable = (ai.openCode or {}).enable or false;
        geminiCli.enable = (ai.geminiCli or {}).enable or false;
      };
    };
  };

  config.desktop.shellEnv = let
    hostCtx = config.desktop.host;
    hyprCfg = hostCtx.hyprland;
    writableWallpaperDir =
      if hostCtx.theme.writableWallpaperDir != null
      then hostCtx.theme.writableWallpaperDir
      else "${config.home.homeDirectory}/nixos/wallpaper";
  in {
    NIXOS_THEME_BIN = "${pkgs.nixos-theme}/bin/nixos-theme";
    NIXOS_SHELL_PATH = "${pkgs.nixos-shell}/share/nixos/shell";
    NIXOS_WALLPAPER_DIR = writableWallpaperDir;
    NIXOS_FALLBACK_WALLPAPER_DIR = hostCtx.theme.wallpaperDir;
    NIXOS_POWER_BACKEND = hostCtx.power.backend;
    NIXOS_CURL_BIN = "${pkgs.curl}/bin/curl";
    NIXOS_ZENITY_BIN = "${pkgs.zenity}/bin/zenity";
    NIXOS_YDOTOOL_BIN = "${pkgs.ydotool}/bin/ydotool";
    NIXOS_HYPR_BLUR =
      if hyprCfg.blur.enable
      then "1"
      else "0";
    NIXOS_HYPR_SHADOW =
      if hyprCfg.shadow.enable
      then "1"
      else "0";
    NIXOS_HYPR_ANIMATIONS =
      if hyprCfg.animations.enable
      then "1"
      else "0";
  };
}
