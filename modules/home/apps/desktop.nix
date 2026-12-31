{
  config,
  lib,
  pkgs,
  ...
}: let
  kdeconnectEnabled = config.desktop.host.services.kdeconnect.enable or false;
in {
  home.packages =
    (with pkgs; [
      brightnessctl
      file-roller
      gnome-calculator
      grim
      hyprpicker
      nautilus
      pavucontrol
      qimgv
      slurp
      tesseract
    ])
    ++ lib.optionals kdeconnectEnabled [pkgs.kdePackages.kdeconnect-kde];
}
