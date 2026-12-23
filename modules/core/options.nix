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
        description = "Live writable wallpaper directory path used by the Desktop Shell for Add/Delete/Apply (defaults to ~/nixos/wallpaper).";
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

    shellStyle = lib.mkOption {
      type = lib.types.enum [
        "clean"
        "lucid"
      ];
      default = "clean";
      description = "Top-level Shell Style preset ('clean' or 'lucid') for the Desktop Shell, hard-gated by the Declarative Layer.";
    };

    lucid = {
      font = lib.mkOption {
        type = lib.types.enum [
          "Google Sans Flex"
          "Inter"
        ];
        default = "Google Sans Flex";
        description = "Font family used by the Desktop Shell when shellStyle is 'lucid' (reverts to 'Inter' in 'clean').";
      };

      jellyMotion = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable damped Jelly spring motion when shellStyle is 'lucid'.";
      };

      expressiveShapes = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable Material 3 Expressive surface shapes when shellStyle is 'lucid'.";
      };

      glassEnable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable glass translucency surfaces when shellStyle is 'lucid'.";
      };

      glassOpacity = lib.mkOption {
        type = lib.types.numbers.between 0.0 1.0;
        default = 0.85;
        description = "Surface opacity (0.0 to 1.0) used when shellStyle is 'lucid' and glassEnable is true.";
      };

      bar = {
        shape = lib.mkOption {
          type = lib.types.enum [
            "islands"
            "notches"
            "full"
          ];
          default = "islands";
          description = "Bar container geometry when shellStyle is 'lucid'.";
        };

        position = lib.mkOption {
          type = lib.types.enum [
            "top"
            "bottom"
          ];
          default = "top";
          description = "Screen edge placement for the bar when shellStyle is 'lucid'.";
        };

        topMargin = lib.mkOption {
          type = lib.types.int;
          default = 10;
          description = "Outer edge margin in logical pixels for the 'islands' bar shape.";
        };

        sideMargin = lib.mkOption {
          type = lib.types.int;
          default = 16;
          description = "Left and right outer margin in logical pixels for the bar.";
        };

        spacing = lib.mkOption {
          type = lib.types.int;
          default = 8;
          description = "Spacing in logical pixels between bar islands or groups.";
        };

        notchFlare = lib.mkOption {
          type = lib.types.int;
          default = 14;
          description = "Radius in logical pixels of concave flares flanking notched bar elements.";
        };

        fullCorner = lib.mkOption {
          type = lib.types.int;
          default = 0;
          description = "Radius in logical pixels of concave screen-corner fillets beneath the 'full' bar.";
        };

        hoverGrow = lib.mkOption {
          type = lib.types.int;
          default = 3;
          description = "Hover growth delta in logical pixels for Lucid bar pills.";
        };

        contentScale = lib.mkOption {
          type = lib.types.numbers.between 0.75 1.5;
          default = 1.0;
          description = "Scale multiplier for Lucid bar item contents (0.75 to 1.5).";
        };

        joinedGroups = lib.mkOption {
          type = lib.types.listOf (lib.types.listOf lib.types.str);
          default = [];
          description = "Groups of bar item names merged into a shared pill or notch container when shellStyle is 'lucid'.";
        };

        joinDividers = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Render subtle hairline dividers between adjacent items inside joined bar groups.";
        };

        popupNotched = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Attach flyout menus and Control Center flush to the bar with concave flares.";
        };

        popupGap = lib.mkOption {
          type = lib.types.int;
          default = 8;
          description = "Floating gap in logical pixels between the bar and popups when popupNotched is false.";
        };

        styles = {
          clock = lib.mkOption {
            type = lib.types.enum [
              "accent"
              "inline"
              "stacked"
            ];
            default = "accent";
            description = "Bar clock visual look when shellStyle is 'lucid'.";
          };

          tray = lib.mkOption {
            type = lib.types.enum [
              "icons"
              "collapsed"
            ];
            default = "icons";
            description = "System tray visual look when shellStyle is 'lucid'.";
          };

          notifications = lib.mkOption {
            type = lib.types.enum [
              "dot"
              "badge"
            ];
            default = "badge";
            description = "Notification bell indicator look when shellStyle is 'lucid'.";
          };

          workspaces = lib.mkOption {
            type = lib.types.enum [
              "inherit"
              "shapes"
              "numbers"
            ];
            default = "inherit";
            description = "Workspace indicator look when shellStyle is 'lucid' ('inherit' defers to topbar.nix).";
          };
        };
      };

      controlCenter = {
        layout = lib.mkOption {
          type = lib.types.enum [
            "classic"
            "column"
            "two-columns"
            "wide"
          ];
          default = "column";
          description = "Control Centre layout preset when shellStyle is 'lucid'.";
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
            default = "bold";
            description = "Slider visual style in Control Centre.";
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
            default = "rings";
            description = "System gauge style in Control Centre.";
          };
        };
      };

      launcher = {
        modes = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable extended LauncherModal modes ('>', '?', '$', '>theme', '>wallpaper', calculator) when shellStyle is 'lucid'.";
        };

        width = lib.mkOption {
          type = lib.types.enum [
            "compact"
            "standard"
            "wide"
          ];
          default = "standard";
          description = "Launcher dialog width preset when shellStyle is 'lucid'.";
        };

        density = lib.mkOption {
          type = lib.types.enum [
            "compact"
            "comfortable"
          ];
          default = "compact";
          description = "Launcher result row spacing preset when shellStyle is 'lucid'.";
        };

        searchPosition = lib.mkOption {
          type = lib.types.enum [
            "top"
            "bottom"
          ];
          default = "bottom";
          description = "Placement of the search bar inside LauncherModal when shellStyle is 'lucid'.";
        };

        modeBar = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the mode tab/pill switcher bar inside LauncherModal when shellStyle is 'lucid'.";
        };
      };

      notifications = {
        grouped = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Group notifications by app with time buckets when shellStyle is 'lucid'.";
        };

        showIcons = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show app avatars/icons on notification cards when shellStyle is 'lucid'.";
        };

        progress = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Render progress bars on notifications providing hints.value.";
        };

        inlineReply = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show inline reply inputs on notifications supporting inline-reply.";
        };
      };

      osd = {
        style = lib.mkOption {
          type = lib.types.enum [
            "notch"
            "pill"
          ];
          default = "notch";
          description = "OSD overlay style ('notch' edge-flush or 'pill' floating capsule) when shellStyle is 'lucid'.";
        };
      };

      session = {
        layout = lib.mkOption {
          type = lib.types.enum [
            "dock"
            "grid"
            "list"
          ];
          default = "dock";
          description = "SessionScreen action layout when shellStyle is 'lucid'.";
        };
      };

      overviewAndSession = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable expressive M3 styling and spring motion on WindowOverview and SessionScreen when shellStyle is 'lucid'.";
      };

      widgets = lib.mkOption {
        type = lib.types.listOf (lib.types.submodule {
          freeformType = lib.types.attrsOf lib.types.anything;
          options = {
            type = lib.mkOption {
              type = lib.types.enum [
                "clock"
                "calendar"
                "weather"
                "system"
                "battery"
                "progress"
                "todo"
                "timer"
                "glance"
                "thermals"
                "network"
                "shortcuts"
                "search"
              ];
              description = "Desktop Widget type to render on the wallpaper layer.";
            };

            variant = lib.mkOption {
              type = lib.types.str;
              default = "default";
              description = "Optional visual variant identifier for this Desktop Widget.";
            };

            anchor = lib.mkOption {
              type = lib.types.enum [
                "top-left"
                "top-center"
                "top-right"
                "center-left"
                "center"
                "center-right"
                "bottom-left"
                "bottom-center"
                "bottom-right"
              ];
              default = "top-left";
              description = "Screen anchor position for this Desktop Widget.";
            };

            offsetX = lib.mkOption {
              type = lib.types.int;
              default = 0;
              description = "Horizontal offset in logical pixels from the anchor edge.";
            };

            offsetY = lib.mkOption {
              type = lib.types.int;
              default = 0;
              description = "Vertical offset in logical pixels from the anchor edge.";
            };
          };
        });
        default = [];
        description = "Declaratively placed Desktop Widgets rendered on the wallpaper layer when shellStyle is 'lucid'.";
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

      workspaceStyle = lib.mkOption {
        type = lib.types.enum [
          "dots"
          "omanix"
        ];
        default = "omanix";
        description = "Default workspace indicator style on the top bar ('dots' or 'omanix').";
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

        clock = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the clock chip in the center of the top bar.";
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

        controlCenter = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Show the Control Center hub icon on the top bar.";
        };
      };
    };
  };
}
