{
  config,
  lib,
  ...
}: let
  gitCfg = config.desktop.host.git;
  hasIdentity = gitCfg.userName != null || gitCfg.userEmail != null;
in {
  programs.git = {
    enable = true;
    settings =
      {
        pull.rebase = true;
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
}
