{pkgs, ...}: {
  programs.mpv = {
    enable = true;
    bindings = {
      "SPACE" = "cycle pause";
      "q" = "quit";
      "f" = "cycle fullscreen";
      "m" = "cycle mute";
      "l" = "cycle loop-file";
      "LEFT" = "seek -5";
      "RIGHT" = "seek 5";
      "UP" = "add volume 5";
      "DOWN" = "add volume -5";
    };
  };

  home.packages = with pkgs; [
    ffmpeg
    playerctl
  ];
}
