{
  config,
  inputs,
  lib,
  pkgs,
  ...
}: let
  appsCfg = config.desktop.host.apps;
  kdeconnectEnabled = config.desktop.host.services.kdeconnect.enable or false;
in {
  home.packages =
    (with pkgs; [
      android-tools
      brightnessctl
      file-roller
      freerdp
      gnome-calculator
      grim
      hyprpicker
      kdePackages.krdc
      kdePackages.okular
      nautilus
      pangolin-cli
      pavucontrol
      qimgv
      slurp
      tesseract
      typst
    ])
    ++ lib.optionals kdeconnectEnabled [pkgs.kdePackages.kdeconnect-kde]
    ++ lib.optionals appsCfg.libreoffice.enable [pkgs.libreoffice]
    ++ lib.optionals appsCfg.telegram.enable [pkgs.telegram-desktop]
    ++ lib.optionals appsCfg.obsStudio.enable [pkgs.obs-studio]
    ++ lib.optionals appsCfg.t3code.enable [
      inputs.t3-flake.packages.${pkgs.stdenv.hostPlatform.system}.t3code
    ];
}
