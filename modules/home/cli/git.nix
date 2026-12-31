{
  config,
  lib,
  ...
}: let
  gitCfg = config.desktop.host.git;
  hasIdentity = gitCfg.userName != null || gitCfg.userEmail != null;
in {
  programs = {
    delta = {
      enable = true;
      enableGitIntegration = true;
      options = {
        line-numbers = true;
        navigate = true;
        side-by-side = false;
        syntax-theme = "ansi";
      };
    };

    git = {
      enable = true;
      settings =
        {
          init.defaultBranch = "main";
          pull.rebase = true;
          push.autoSetupRemote = true;
          fetch.prune = true;
          merge.conflictstyle = "zdiff3";
          diff = {
            algorithm = "histogram";
            colorMoved = "default";
          };
          rebase.autoStash = true;
          rerere.enabled = true;
        }
        // lib.optionalAttrs hasIdentity {
          user =
            lib.optionalAttrs (gitCfg.userName != null) {
              name = gitCfg.userName;
            }
            // lib.optionalAttrs (gitCfg.userEmail != null) {
              email = gitCfg.userEmail;
            };
        };
    };
  };
}
