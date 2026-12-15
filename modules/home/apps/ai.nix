{
  config,
  lib,
  pkgs,
  ...
}: let
  aiCfg = config.rice.host.apps.ai;
in {
  config = lib.mkMerge [
    (lib.mkIf aiCfg.claudeCode.enable {
      home.packages = [
        pkgs.llm-agents.claude-code
      ];
    })

    (lib.mkIf aiCfg.openCode.enable {
      home.packages = [
        pkgs.llm-agents.opencode
      ];
    })

    (lib.mkIf aiCfg.geminiCli.enable {
      home.packages = [
        pkgs.llm-agents.gemini-cli
      ];
    })
  ];
}
