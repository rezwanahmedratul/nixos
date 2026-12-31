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

    userFullName = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Optional full name (GECOS description) for the primary user account, shown on login and lock screens.";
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
        description = "Declarative matugen scheme type enforced by the Desktop Shell.";
      };

      transparencyEnabled = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Declarative adaptive transparency toggle for the Desktop Shell.";
      };

      transitionKind = lib.mkOption {
        type = lib.types.enum [
          "slanted"
          "crossfade"
          "instant"
        ];
        default = "slanted";
        description = "Declarative wallpaper transition style for the Desktop Shell.";
      };

      wallpaperDir = lib.mkOption {
        type = lib.types.either lib.types.path lib.types.str;
        default = ../../wallpaper;
        description = "Bundled read-only fallback directory of wallpapers inside the repo.";
      };

      writableWallpaperDir = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Live writable wallpaper directory path used by the Desktop Shell for Add/Delete/Apply (defaults to ~/nixos/wallpaper).";
      };
    };

    apps = {
      libreoffice.enable = lib.mkEnableOption "LibreOffice office suite";

      telegram.enable = lib.mkEnableOption "Telegram Desktop";

      localsend.enable = lib.mkEnableOption "LocalSend local network file sharing";

      obsStudio.enable = lib.mkEnableOption "OBS Studio";

      abDownloadManager.enable = lib.mkEnableOption "AB Download Manager via custom-packages";

      altersend.enable = lib.mkEnableOption "AlterSend cross-platform file transfer app via custom-packages";

      t3code.enable = lib.mkEnableOption "T3 Code desktop app and bundled CLI via custom-packages";

      vscode.enable = lib.mkEnableOption "Visual Studio Code (keeps own editor theme)";

      antigravity.enable = lib.mkEnableOption "Google Antigravity IDE via antigravity-nix (keeps own editor theme)";

      ai = {
        claudeCode.enable = lib.mkEnableOption "Claude Code CLI via llm-agents";

        openCode.enable = lib.mkEnableOption "OpenCode CLI via llm-agents";

        geminiCli.enable = lib.mkEnableOption "Gemini CLI via llm-agents";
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

    desktopShell = {
      font = lib.mkOption {
        type = lib.types.enum [
          "Google Sans Flex"
          "Inter"
        ];
        default = "Google Sans Flex";
        description = "Font family used by the Desktop Shell, hard-gated by the Declarative Layer.";
      };

      reduceMotion = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Disable or snap Desktop Shell animations and transition durations.";
      };

      controlCenter = {
        layout = lib.mkOption {
          type = lib.types.enum [
            "classic"
            "column"
            "two-columns"
            "wide"
          ];
          default = "two-columns";
          description = "Control Centre layout preset.";
        };

        cardBehindBlocks = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Wrap each Control Centre block in an elevated tonal card.";
        };

        styles = {
          sliders = lib.mkOption {
            type = lib.types.enum [
              "bold"
              "plain"
              "thin"
              "wavy"
            ];
            default = "thin";
            description = "Slider visual style in Control Centre and AudioMenu.";
          };

          bigTiles = lib.mkOption {
            type = lib.types.enum [
              "pill"
              "shapes"
              "compact"
              "outline"
            ];
            default = "pill";
            description = "Big connectivity tile style (Wi-Fi / Bluetooth) in Control Centre.";
          };

          tiles = lib.mkOption {
            type = lib.types.enum [
              "round"
              "shapes"
              "icons"
              "square"
            ];
            default = "round";
            description = "Quick toggle tile style in Control Centre.";
          };

          gauges = lib.mkOption {
            type = lib.types.enum [
              "rings"
              "bars"
              "tiles"
              "compact"
              "graph"
              "dial"
            ];
            default = "tiles";
            description = "System gauge style in Control Centre.";
          };
        };
      };

      launcher = {
        provider = lib.mkOption {
          type = lib.types.enum [
            "quickshell"
            "vicinae"
          ];
          default = "quickshell";
          description = "Launcher backend for keybinds, top-bar button, and clipboard tile ('quickshell' or 'vicinae').";
        };

        modes = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable extended LauncherModal modes ('>', '?', '$', '>theme', '>wallpaper', calculator).";
        };

        width = lib.mkOption {
          type = lib.types.enum [
            "compact"
            "standard"
            "wide"
          ];
          default = "wide";
          description = "Launcher dialog width preset.";
        };

        density = lib.mkOption {
          type = lib.types.enum [
            "compact"
            "comfortable"
          ];
          default = "compact";
          description = "Launcher result row spacing preset.";
        };

        searchPosition = lib.mkOption {
          type = lib.types.enum [
            "top"
            "bottom"
          ];
          default = "bottom";
          description = "Placement of the search bar inside LauncherModal.";
        };

        modeBar = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Show the mode tab/pill switcher bar inside LauncherModal.";
        };
      };

      notifications = {
        showIcons = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show app avatars/icons on notification cards.";
        };

        progress = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Render progress bars on notifications providing hints.value.";
        };

        inlineReply = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show inline reply inputs on notifications supporting inline-reply.";
        };
      };

      nightLight = {
        enable = lib.mkEnableOption "Night Light (hyprsunset) blue-light filter support";

        temperature = lib.mkOption {
          type = lib.types.ints.between 1000 6500;
          default = 4000;
          description = "Night Light color temperature in Kelvin when enabled.";
        };

        dayTemperature = lib.mkOption {
          type = lib.types.ints.between 3000 10000;
          default = 6500;
          description = "Daytime color temperature in Kelvin when Night Light is disabled.";
        };
      };
    };

    bar = {
      height = lib.mkOption {
        type = lib.types.ints.between 22 56;
        default = 38;
        description = "Default top bar height in logical pixels.";
      };

      clock24h = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to default the top bar clock to 24-hour format.";
      };

      topMargin = lib.mkOption {
        type = lib.types.int;
        default = 0;
        description = "Outer top margin in logical pixels for the top bar.";
      };

      sideMargin = lib.mkOption {
        type = lib.types.int;
        default = 4;
        description = "Left and right outer margin in logical pixels for the top bar.";
      };

      spacing = lib.mkOption {
        type = lib.types.int;
        default = 3;
        description = "Spacing in logical pixels between unjoined top bar items.";
      };

      contentScale = lib.mkOption {
        type = lib.types.numbers.between 0.75 1.5;
        default = 1.0;
        description = "Scale multiplier for top bar item contents (0.75 to 1.5).";
      };

      popupGap = lib.mkOption {
        type = lib.types.int;
        default = 8;
        description = "Floating gap in logical pixels between the top bar and anchored popups.";
      };

      joinedGroups = lib.mkOption {
        type = lib.types.listOf (lib.types.listOf lib.types.str);
        default = [
          ["wifi" "bluetooth" "brightness" "audio" "battery"]
        ];
        description = "Groups of top bar item names tightly spaced together as a Status Group.";
      };

      clockActions = lib.mkOption {
        type = lib.types.listOf (lib.types.enum [
          "screenshot"
          "ocr"
          "record"
          "warp"
          "stayAwake"
          "lidGuard"
        ]);
        default = [
          "screenshot"
          "ocr"
          "record"
          "warp"
          "stayAwake"
          "lidGuard"
        ];
        description = "Ordered list of quick-action icons shown in the Clock Actions cluster left of the clock.";
      };

      styles = {
        clock = lib.mkOption {
          type = lib.types.enum [
            "accent"
            "inline"
            "stacked"
          ];
          default = "inline";
          description = "Bar clock visual look.";
        };

        tray = lib.mkOption {
          type = lib.types.enum [
            "icons"
            "collapsed"
          ];
          default = "icons";
          description = "System tray visual look.";
        };

        notifications = lib.mkOption {
          type = lib.types.enum [
            "dot"
            "badge"
          ];
          default = "dot";
          description = "Notification bell indicator look.";
        };
      };

      show = {
        launcher = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the NixOS launcher button on the left side of the top bar.";
        };

        workspaces = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the workspace indicator cluster on the top bar.";
        };

        clockActions = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the hover-reveal Clock Actions cluster immediately to the left of the clock.";
        };

        clock = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the clock chip in the center of the top bar.";
        };

        updates = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the Updates Menu anchor immediately to the right of the clock.";
        };

        weather = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the compact weather readout beside the clock in the center of the top bar.";
        };

        indicators = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show active conditional status indicators (recording, mic, timer, caps lock, layout, stay awake, DND).";
        };

        tray = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the system tray icons on the top bar.";
        };

        notifications = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the dedicated notifications bell icon on the top bar.";
        };

        todo = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Show the Todo flyout icon on the top bar.";
        };

        wifi = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the Wi-Fi / network flyout icon on the top bar.";
        };

        bluetooth = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the Bluetooth flyout icon on the top bar.";
        };

        brightness = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the display brightness flyout icon on the top bar when a backlight is available.";
        };

        audio = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the audio / volume flyout icon on the top bar.";
        };

        battery = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the iOS-style battery / power flyout indicator on the top bar.";
        };
      };
    };

    weather = {
      city = lib.mkOption {
        type = lib.types.str;
        default = "";
        description = "Default weather city query (empty uses IP geolocation).";
      };

      fahrenheit = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Display weather temperatures in Fahrenheit instead of Celsius.";
      };

      intervalMin = lib.mkOption {
        type = lib.types.ints.between 5 180;
        default = 15;
        description = "Weather refresh interval in minutes (5–180).";
      };
    };
  };
}
