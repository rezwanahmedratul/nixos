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
      freerdp
      gnome-calculator
      gpu-screen-recorder
      grim
      hyprpicker
      kdePackages.kdeconnect-kde
      kdePackages.krdc
      kdePackages.okular
      nautilus
      pangolin-cli
      pavucontrol
      qimgv
      slurp
      t3code
      tesseract
      typst
    ])
    ++ lib.optionals appsCfg.libreoffice.enable [pkgs.libreoffice]
    ++ lib.optionals appsCfg.telegram.enable [pkgs.telegram-desktop]
    ++ lib.optionals appsCfg.obsStudio.enable [pkgs.obs-studio];
}
