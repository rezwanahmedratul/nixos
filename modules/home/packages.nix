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

  riceRecord = pkgs.writeShellApplication {
    name = "rice-record";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gnugrep
      pkgs.gpu-screen-recorder
      pkgs.jq
      pkgs.libnotify
      pkgs.procps
    ];
    text = ''
      state_file="''${XDG_RUNTIME_DIR:-/tmp}/rice-record.file"

      if pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1; then
        pkill -SIGINT -f '(^|/)gpu-screen-recorder( |$)' || true
        for _ in $(seq 1 20); do
          pgrep -f '(^|/)gpu-screen-recorder( |$)' >/dev/null 2>&1 || break
          sleep 0.1
        done

        saved_path=""
        if [ -f "$state_file" ]; then
          saved_path="$(cat "$state_file" 2>/dev/null || true)"
          rm -f "$state_file"
        fi

        if [ -n "$saved_path" ] && [ -f "$saved_path" ]; then
          notify-send "Screen Recording" "Saved: $saved_path" || true
        else
          notify-send "Screen Recording" "Recording stopped" || true
        fi
        exit 0
      fi

      out_dir="''${XDG_VIDEOS_DIR:-$HOME/Videos}/Recordings"
      mkdir -p "$out_dir"
      out_file="$out_dir/recording-$(date +'%Y-%m-%d_%H-%M-%S').mp4"

      target="portal"
      if command -v hyprctl >/dev/null 2>&1; then
        mon="$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused == true) | .name' | head -n 1 || true)"
        if [ -n "$mon" ]; then
          target="$mon"
        fi
      fi

      audio_args=()
      if gpu-screen-recorder --list-audio-devices 2>/dev/null | grep -q '^default_output|'; then
        audio_args=(-a default_output)
      fi

      printf '%s\n' "$out_file" > "$state_file"
      notify-send "Screen Recording" "Started recording ($target)" || true
      exec gpu-screen-recorder -w "$target" -f 60 "''${audio_args[@]}" -o "$out_file"
    '';
  };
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
      riceRecord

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
