{
  inputs,
  pkgs,
  ...
}: {
  home.packages = [
    inputs.ghee.packages.${pkgs.stdenv.hostPlatform.system}.ghee
  ];

  programs = {
    lazygit = {
      enable = true;
      settings = {
        disableStartupPopups = true;
        notARepository = "skip";
        promptToReturnFromSubprocess = false;
        update.method = "never";
        os.editPreset = "nvim";
        git.pagers = [
          {
            colorArg = "always";
            pager = "delta --paging=never";
          }
        ];
        gui = {
          border = "rounded";
          showIcons = true;
          showListFooter = false;
          showRandomTip = false;
          showCommandLog = false;
          showBottomLine = false;
          nerdFontsVersion = "3";
        };
      };
    };

    gh = {
      enable = true;
      settings = {
        git_protocol = "https";
        prompt = "enabled";
        editor = "nvim";
      };
    };
  };
}
