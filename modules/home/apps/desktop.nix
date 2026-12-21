{
  config,
  lib,
  pkgs,
  ...
}: let
  appsCfg = config.desktop.host.apps;
in {
  home.packages =
    (with pkgs; [
      android-tools
      brightnessctl
      file-roller
      gnome-calculator
      gpu-screen-recorder
      grim
      hyprpicker
      kdePackages.kdeconnect-kde
      kdePackages.okular
      nautilus
      pavucontrol
      qimgv
      slurp
      tesseract
      typst
    ])
    ++ lib.optionals appsCfg.libreoffice.enable [pkgs.libreoffice]
    ++ lib.optionals appsCfg.telegram.enable [pkgs.telegram-desktop]
    ++ lib.optionals appsCfg.obsStudio.enable [pkgs.obs-studio];
}
