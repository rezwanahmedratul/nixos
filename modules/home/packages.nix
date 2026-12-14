{
  lib,
  pkgs,
  ...
}: let
  ocrRegion = pkgs.writeShellScriptBin "ocr-region" ''
    set -euo pipefail
    img="$(mktemp --suffix=.png)"
    trap 'rm -f "$img"' EXIT

    region="$(${pkgs.slurp}/bin/slurp)"
    [ -n "$region" ] || exit 0

    ${pkgs.grim}/bin/grim -g "$region" "$img"
    ${pkgs.tesseract}/bin/tesseract "$img" stdout 2>/dev/null | ${pkgs.wl-clipboard}/bin/wl-copy
  '';
in {
  programs = {
    nh = {
      enable = true;
      clean = {
        enable = true;
        extraArgs = "--keep-since 7d --keep 5";
      };
    };

    yazi = {
      enable = true;
      enableZshIntegration = true;
      shellWrapperName = "yy";
    };

    btop = {
      enable = true;
      settings = {
        vim_keys = true;
        rounded_corners = true;
        theme_background = false;
        proc_tree = true;
        show_uptime = true;
        show_coretemp = true;
        cpu_sensor = "auto";
        show_disks = true;
        only_physical = true;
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
        "--border=none"
        "--info=hidden"
        "--header=''"
        "--prompt='/ '"
        "-i"
        "--preview='bat --style=numbers --color=always --line-range :500 {}'"
        "--preview-window=right:60%:wrap"
      ];
    };

    zoxide = {
      enable = true;
      enableZshIntegration = true;
      options = ["--cmd cd"];
    };

    ripgrep.enable = true;

    lazygit = {
      enable = true;
      settings = {
        disableStartupPopups = true;
        notARepository = "skip";
        promptToReturnFromSubprocess = false;
        update.method = "never";
        gui = {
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
      };
    };

    mpv = {
      enable = true;
      bindings = {
        "SPACE" = "cycle pause";
        "q" = "quit";
        "f" = "cycle fullscreen";
        "m" = "cycle mute";
        "l" = "cycle loop-file";
        "LEFT" = "seek -5";
        "RIGHT" = "seek 5";
        "UP" = "add volume 5";
        "DOWN" = "add volume -5";
      };
    };

    direnv = {
      enable = true;
      nix-direnv.enable = true;
      enableZshIntegration = true;
    };
  };

  home = {
    packages = with pkgs; [
      ocrRegion

      # CLI helpers
      _7zz
      fd
      ffmpeg
      jq
      libnotify
      nix-output-monitor
      nvd
      playerctl
      unzip
      wl-clipboard

      # Desktop utilities
      android-tools
      brightnessctl
      file-roller
      gnome-calculator
      gpu-screen-recorder
      grim
      hyprpicker
      kdePackages.kdeconnect-kde
      kdePackages.okular
      nautilus
      pavucontrol
      qimgv
      slurp
      tesseract
      typst

      # C / C++ / Rust / Python toolchains
      cargo
      clang
      clippy
      cmake
      # Both gcc-wrapper and clang-wrapper ship bin/cpp; prefer gcc in home-manager-path.
      (lib.hiPrio gcc)
      gdb
      gnumake
      pkg-config
      python3
      rustc
      rustfmt
    ];

    shellAliases = {
      ls = "eza";
      ll = "eza -lh --no-user --long";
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
