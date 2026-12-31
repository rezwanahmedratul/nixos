{pkgs, ...}: {
  programs = {
    nh = {
      enable = true;
      clean = {
        enable = true;
        extraArgs = "--keep-since 7d --keep 5";
      };
    };

    bat = {
      enable = true;
      config = {
        pager = "less -FR";
        style = "full";
        theme = "ansi";
      };
      extraPackages = with pkgs.bat-extras; [
        batman
        batpipe
        batgrep
      ];
    };

    eza = {
      enable = true;
      icons = "auto";
      git = true;
      enableZshIntegration = true;
      extraOptions = [
        "--group-directories-first"
        "--no-quotes"
        "--header"
      ];
    };

    fzf = {
      enable = true;
      enableZshIntegration = true;
      colors = {
        "fg+" = "4";
        "bg+" = "-1";
        "fg" = "7";
        "bg" = "-1";
        "prompt" = "8";
        "pointer" = "4";
        "hl" = "2";
        "hl+" = "2";
      };
      defaultOptions = [
        "--margin=1"
        "--layout=reverse"
        "--border=rounded"
        "--info=hidden"
        "--header=''"
        "--prompt='/ '"
        "-i"
        "--preview='if [ -d {} ]; then eza --tree --level=2 --color=always {}; else bat --style=numbers --color=always --line-range :500 {}; fi'"
        "--preview-window=right:60%:wrap"
      ];
    };

    zoxide = {
      enable = true;
      enableZshIntegration = true;
      options = ["--cmd cd"];
    };

    ripgrep.enable = true;

    direnv = {
      enable = true;
      nix-direnv.enable = true;
      enableZshIntegration = true;
      config.global.hide_env_diff = true;
    };
  };

  home = {
    packages = with pkgs; [
      _7zz
      alejandra
      duf
      dysk
      fastfetch
      fd
      jq
      killall
      libnotify
      lm_sensors
      mtr
      nano
      nix-output-monitor
      nvd
      pciutils
      socat
      tealdeer
      unrar
      unzip
      usbutils
      wget
      wl-clipboard
    ];

    shellAliases = {
      ls = "eza";
      ll = "eza -lh --no-user";
      la = "eza -lah";
      lt = "eza --tree --level=2";
      tree = "eza --tree";
    };

    sessionVariables = {
      MANPAGER = "sh -c 'col -bx | bat -l man -p'";
      MANROFFOPT = "-c";
    };
  };
}
