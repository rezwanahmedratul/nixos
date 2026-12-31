{
  config,
  pkgs,
  ...
}: let
  uiFont = config.desktop.host.desktopShell.font;
in {
  programs.mpv = {
    enable = true;
    config = {
      vo = "gpu-next";
      hwdec = "auto-safe";
      keep-open = "yes";
      save-position-on-quit = true;
      osd-font = uiFont;
      sub-font = uiFont;
    };
    bindings = {
      # ########## Playback ##########
      "SPACE" = "cycle pause";
      "q" = "quit";
      "f" = "cycle fullscreen";
      "m" = "cycle mute";
      "l" = "cycle loop-file";

      # ########## Seeking ##########
      "LEFT" = "seek -5";
      "RIGHT" = "seek 5";
      "UP" = "add volume 5";
      "DOWN" = "add volume -5";
      "Ctrl+LEFT" = "seek -60";
      "Ctrl+RIGHT" = "seek 60";
      "Shift+UP" = "add volume 1";
      "Shift+DOWN" = "add volume -1";

      # ########## Volume ##########
      "+" = "add volume 2";
      "-" = "add volume -2";
      "9" = "add volume -2";
      "0" = "add volume 2";

      # ########## Speed ##########
      "[" = "add speed -0.1";
      "]" = "add speed 0.1";
      "\\" = "set speed 1.0";

      # ########## Video Adjust ##########
      "b" = "add brightness 5";
      "B" = "add brightness -5";
      "c" = "add contrast 5";
      "C" = "add contrast -5";
      "s" = "add saturation 5";
      "S" = "add saturation -5";

      # ########## Subtitles ##########
      "v" = "cycle sub";
      "V" = "cycle sub down";
      "j" = "add sub-delay 0.1";
      "J" = "add sub-delay -0.1";
      "z" = "add sub-scale 0.1";
      "Z" = "add sub-scale -0.1";

      # ########## Audio Tracks ##########
      "a" = "cycle audio";
      "A" = "cycle audio down";

      # ########## Screenshots ##########
      "Ctrl+s" = "screenshot";
      "Ctrl+S" = "screenshot video";
    };
  };

  home.packages = with pkgs; [
    ffmpeg
    playerctl
  ];
}
