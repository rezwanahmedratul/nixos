{
  lib,
  pkgs,
  osConfig ? null,
  ...
}: let
  hasApps = osConfig != null && osConfig ? nixos && osConfig.nixos ? apps;
  appsCfg =
    if hasApps
    then osConfig.nixos.apps
    else {
      libreoffice.enable = false;
      telegram.enable = false;
      obsStudio.enable = false;
    };
in {
  home.packages =
    lib.optionals appsCfg.libreoffice.enable [pkgs.libreoffice]
    ++ lib.optionals appsCfg.telegram.enable [pkgs.telegram-desktop]
    ++ lib.optionals appsCfg.obsStudio.enable [pkgs.obs-studio];
}
