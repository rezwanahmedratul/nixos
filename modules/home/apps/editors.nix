{
  config,
  lib,
  pkgs,
  ...
}: let
  appsCfg = config.desktop.host.apps;
in {
  config = lib.mkMerge [
    (lib.mkIf appsCfg.vscode.enable {
      # Keep VS Code on its own declarative editor theme (never mutated by matugen).
      programs.vscode = {
        enable = true;
        profiles.default.userSettings = {
          "workbench.colorTheme" = lib.mkDefault "Default Dark Modern";
          "files.autoSave" = lib.mkDefault "afterDelay";
          "files.autoSaveDelay" = lib.mkDefault 1000;
        };
      };
    })

    (lib.mkIf appsCfg.antigravity.enable {
      # Keep Google Antigravity IDE on its own editor theme (never mutated by matugen).
      home.packages = [
        pkgs.google-antigravity-ide
      ];
    })
  ];
}
