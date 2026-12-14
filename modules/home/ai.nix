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
      vscode.enable = false;
      antigravity.enable = false;
      ai = {
        claudeCode.enable = false;
        openCode.enable = false;
        geminiCli.enable = false;
      };
    };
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

    (lib.mkIf appsCfg.ai.claudeCode.enable {
      home.packages = [
        pkgs.llm-agents.claude-code
      ];
    })

    (lib.mkIf appsCfg.ai.openCode.enable {
      home.packages = [
        pkgs.llm-agents.opencode
      ];
    })

    (lib.mkIf appsCfg.ai.geminiCli.enable {
      home.packages = [
        pkgs.llm-agents.gemini-cli
      ];
    })
  ];
}
