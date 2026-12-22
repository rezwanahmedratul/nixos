{lib, ...}: {
  options.nixos = {
    host = lib.mkOption {
      type = lib.types.str;
      description = "Host name for this NixOS system.";
    };

    user = lib.mkOption {
      type = lib.types.str;
      description = "Primary normal user account name for this Host.";
    };

    stateVersion = lib.mkOption {
      type = lib.types.str;
      default = "25.11";
      description = "NixOS system.stateVersion for this Host.";
    };

    home = {
      stateVersion = lib.mkOption {
        type = lib.types.str;
        default = "25.11";
        description = "Home Manager home.stateVersion for the primary user.";
      };
    };

    git = {
      userName = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional Git user.name configured in Home Manager when non-null.";
      };

      userEmail = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional Git user.email configured in Home Manager when non-null.";
      };
    };

    hyprland = {
      keyboardLayout = lib.mkOption {
        type = lib.types.str;
        default = "us";
        description = "XKB keyboard layout(s) passed to Hyprland input.kb_layout.";
      };

      keyboardVariant = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "XKB keyboard variant(s) passed to Hyprland input.kb_variant.";
      };
    };

    theme = {
      wallpaper = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        default = "${../../wallpaper}/tree.png";
        description = "Initial Declarative Layer seed wallpaper path for the Runtime Layer.";
      };

      mode = lib.mkOption {
        type = lib.types.enum [
          "dark"
          "light"
        ];
        default = "dark";
        description = "Initial color polarity mode seeded into the Runtime Layer.";
      };

      scheme = lib.mkOption {
        type = lib.types.enum [
          "tonal-spot"
          "vibrant"
          "expressive"
          "fidelity"
          "content"
          "neutral"
          "monochrome"
          "rainbow"
          "fruit-salad"
        ];
        default = "tonal-spot";
        description = "Initial matugen scheme type seeded into the Runtime Layer.";
      };

      wallpaperDir = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        default = ../../wallpaper;
        description = "Bundled read-only fallback directory of wallpapers inside the repo.";
      };

      writableWallpaperDir = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Live writable wallpaper directory path used by the Desktop Shell for Add/Delete/Apply (defaults to ~/nixos-desktop/wallpaper).";
      };

      sddmWallpaper = lib.mkOption {
        type = lib.types.nullOr (lib.types.either lib.types.path lib.types.str);
        default = null;
        description = "Optional Declarative Layer SilentSDDM background override; defaults to nixos.theme.wallpaper when null.";
      };
    };

    apps = {
      libreoffice.enable = lib.mkEnableOption "LibreOffice office suite";

      telegram.enable = lib.mkEnableOption "Telegram Desktop";

      localsend.enable = lib.mkEnableOption "LocalSend local network file sharing";

      obsStudio.enable = lib.mkEnableOption "OBS Studio";

      vscode.enable = lib.mkEnableOption "Visual Studio Code (keeps own editor theme)";

      antigravity.enable = lib.mkEnableOption "Google Antigravity IDE via antigravity-nix (keeps own editor theme)";

      ai = {
        claudeCode.enable = lib.mkEnableOption "Claude Code CLI via llm-agents";

        openCode.enable = lib.mkEnableOption "OpenCode CLI via llm-agents";

        geminiCli.enable = lib.mkEnableOption "Gemini CLI via llm-agents";
      };
    };

    shell = {
      bar = {
        transparent = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Whether the Desktop Shell top bar background starts fully transparent.";
        };
      };
    };

    terminal = {
      default = lib.mkOption {
        type = lib.types.enum [
          "alacritty"
          "kitty"
          "ghostty"
        ];
        default = "alacritty";
        description = "Default terminal emulator for this Host.";
      };

      alacritty.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to enable the Alacritty terminal emulator.";
      };

      kitty.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable the Kitty terminal emulator.";
      };

      ghostty.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable the Ghostty terminal emulator.";
      };
    };
  };
}
