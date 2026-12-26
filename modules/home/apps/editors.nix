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
          "workbench.colorTheme" = lib.mkDefault "Dark Modern";
          "files.autoSave" = lib.mkDefault "afterDelay";
          "files.autoSaveDelay" = lib.mkDefault 1000;
          "git.confirmSync" = lib.mkDefault "false";
          "workbench.activityBar.compact" = lib.mkDefault "true";
          "git.autofetch" = lib.mkDefault "true";
          "git.enableSmartCommit" = lib.mkDefault "true";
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
