{
  lib,
  pkgs,
  pkgsWithOverlay,
  self,
  vmCfg,
}: let
  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
  generatedTargets = self.lib.state.generatedTargets;
  targets = self.lib.state.targets;
  badTargetEval = builtins.tryEval (builtins.seq (self.lib.state.generatedPath "/tmp" "nonexistent-target") true);
in
  assert lib.assertMsg (builtins.length generatedTargets > 0) "lib.state.generatedTargets must be non-empty";
  assert lib.assertMsg (builtins.length generatedTargets == builtins.length targets) "lib.state.generatedTargets must match lib.state.targets length";
  assert lib.assertMsg (lib.unique generatedTargets == generatedTargets) "lib.state.generatedTargets must not contain duplicates";
  assert lib.assertMsg (lib.all (t: builtins.isString t && t != "") generatedTargets) "lib.state.generatedTargets entries must be non-empty strings";
  assert lib.assertMsg (!badTargetEval.success) "lib.state.generatedPath must reject unknown targets";
    pkgs.runCommand "theme-engine-sandbox" {
      nativeBuildInputs = [
        pkgsWithOverlay.nixos-theme
        pkgs.jq
        pkgs.lua
        pkgs.python3
        pkgs.gnugrep
      ];
    } ''
      set -euo pipefail

      export HOME="$TMPDIR/home"
      export XDG_STATE_HOME="$TMPDIR/state"
      mkdir -p "$HOME" "$XDG_STATE_HOME"

      STATE_ROOT="$XDG_STATE_HOME/nixos"
      GEN_DIR="$STATE_ROOT/generated"
      DEFAULT_WP=${lib.escapeShellArg "${vmCfg.nixos.theme.wallpaper}"}
      ALT_WP=${lib.escapeShellArg "${../wallpaper/granite_waves.png}"}
      ALT_WP2=${lib.escapeShellArg "${../wallpaper}/Cyan Landscape.jpg"}

      run_activation() {
        run() {
          "$@"
        }
        eval ${lib.escapeShellArg hmUser.home.activation.nixosDesktopThemeSeed.data}
      }

      # 1. Empty state activation seeds writable state.json, current-wallpaper, and generated/*
      run_activation

      test -f "$STATE_ROOT/state.json"
      test ! -L "$STATE_ROOT/state.json"
      test -w "$STATE_ROOT/state.json"
      test "$(stat -c %a "$STATE_ROOT/state.json")" = "644"
      jq -e --arg wp "$DEFAULT_WP" '.wallpaper == $wp and .mode == "dark" and .scheme == "tonal-spot"' "$STATE_ROOT/state.json" >/dev/null

      test -L "$STATE_ROOT/current-wallpaper"
      test "$(readlink -f "$STATE_ROOT/current-wallpaper")" = "$(readlink -f "$DEFAULT_WP")"

      EXPECTED_TARGETS=(${lib.concatStringsSep " " (map lib.escapeShellArg generatedTargets)})

      for f in "''${EXPECTED_TARGETS[@]}"; do
        p="$GEN_DIR/$f"
        test -f "$p"
        test ! -L "$p"
        test -w "$p"
        test -s "$p"
        test "$(stat -c %a "$p")" = "644"
        case "$(readlink -f "$p")" in
          /nix/store/*)
            echo "FAIL: $p points into /nix/store" >&2
            exit 1
            ;;
        esac
      done

      # 2. Re-running activation preserves user-modified wallpaper & light mode in state.json
      jq -n --arg wp "$ALT_WP" '{wallpaper: $wp, mode: "light", scheme: "tonal-spot"}' > "$STATE_ROOT/state.json"
      chmod 0644 "$STATE_ROOT/state.json"

      run_activation

      jq -e --arg wp "$ALT_WP" '.wallpaper == $wp and .mode == "light" and .scheme == "tonal-spot"' "$STATE_ROOT/state.json" >/dev/null

      # 3. Invoking nixos-theme updates state without unlinking colors.json inode and writes valid outputs
      CONSOLE_STAGE="$TMPDIR/nixos-console"
      mkdir -p "$CONSOLE_STAGE"
      export NIXOS_CONSOLE_STAGE_DIR="$CONSOLE_STAGE"
      inode_before="$(stat -c %i "$GEN_DIR/colors.json")"
      nixos-theme "$ALT_WP" light vibrant
      inode_after="$(stat -c %i "$GEN_DIR/colors.json")"
      test "$inode_before" = "$inode_after"
      test -f "$CONSOLE_STAGE/vtrgb"
      test ! -L "$CONSOLE_STAGE/vtrgb"
      cmp -s "$GEN_DIR/vtrgb" "$CONSOLE_STAGE/vtrgb"

      jq -e --arg wp "$(readlink -f "$ALT_WP")" '.wallpaper == $wp and .mode == "light" and .scheme == "vibrant"' "$STATE_ROOT/state.json" >/dev/null
      test "$(readlink -f "$STATE_ROOT/current-wallpaper")" = "$(readlink -f "$ALT_WP")"

      # Validate colors.json schema & absence of ^on[A-Z] keys
      jq -e --arg wp "$(readlink -f "$ALT_WP")" '
        def is_hex: type == "string" and test("^#[0-9a-fA-F]{6}$");
        .mode == "light"
        and .isDarkMode == false
        and .scheme == "vibrant"
        and .wallpaper == $wp
        and (.colors.primary | is_hex)
        and (.colors.surfaceTint | is_hex)
        and (.colors.fgSurface | is_hex)
        and (.colors.altSurface | is_hex)
        and (.colors.success | is_hex)
        and (.colors.fgSuccess | is_hex)
        and (.colors.successContainer | is_hex)
        and (.colors.fgSuccessContainer | is_hex)
        and (.colors.primaryFixed | is_hex)
        and (.colors.primaryFixedDim | is_hex)
        and (.colors.fgPrimaryFixed | is_hex)
        and (.colors.fgPrimaryFixedVariant | is_hex)
        and (.colors.secondaryFixed | is_hex)
        and (.colors.secondaryFixedDim | is_hex)
        and (.colors.fgSecondaryFixed | is_hex)
        and (.colors.fgSecondaryFixedVariant | is_hex)
        and (.colors.tertiaryFixed | is_hex)
        and (.colors.tertiaryFixedDim | is_hex)
        and (.colors.fgTertiaryFixed | is_hex)
        and (.colors.fgTertiaryFixedVariant | is_hex)
        and ([paths | .[-1] | strings | select(test("^on[A-Z]"))] | length == 0)
      ' "$GEN_DIR/colors.json" >/dev/null

      # Validate scheme-* prefix normalization and dark semantic success tokens
      nixos-theme "$ALT_WP2" dark scheme-expressive
      inode_after2="$(stat -c %i "$GEN_DIR/colors.json")"
      test "$inode_before" = "$inode_after2"
      jq -e --arg wp "$(readlink -f "$ALT_WP2")" '.wallpaper == $wp and .mode == "dark" and .scheme == "expressive"' "$STATE_ROOT/state.json" >/dev/null
      jq -e '
        def is_hex: type == "string" and test("^#[0-9a-fA-F]{6}$");
        .mode == "dark"
        and .isDarkMode == true
        and (.colors.surfaceTint | is_hex)
        and (.colors.success | is_hex)
        and (.colors.fgSuccess | is_hex)
        and (.colors.successContainer | is_hex)
        and (.colors.fgSuccessContainer | is_hex)
        and (.colors.primaryFixed | is_hex)
        and ([paths | .[-1] | strings | select(test("^on[A-Z]"))] | length == 0)
      ' "$GEN_DIR/colors.json" >/dev/null

      # Validate Lua targets
      luac -p "$GEN_DIR/hyprland-colors.lua"
      luac -p "$GEN_DIR/nixvim-colors.lua"
      lua - "$GEN_DIR/hyprland-colors.lua" "$GEN_DIR/nixvim-colors.lua" <<'EOF'
        local h = assert(dofile(arg[1]))
        assert(type(h) == "table" and type(h.active_border) == "table" and #h.active_border == 2)
        local n = assert(dofile(arg[2]))
        assert(type(n) == "table" and type(n.primary) == "string")
      EOF

      # Validate TOML target
      python3 -c 'import sys, tomllib; d = tomllib.load(open(sys.argv[1], "rb")); assert "colors" in d and "primary" in d["colors"]' "$GEN_DIR/alacritty.toml"

      # Validate shell OSC script
      sh -n "$GEN_DIR/osc-colors.sh"
      osc_out="$(sh "$GEN_DIR/osc-colors.sh")"
      printf '%s' "$osc_out" | grep -q $'\033]10;#'
      printf '%s' "$osc_out" | grep -q $'\033]11;#'
      printf '%s' "$osc_out" | grep -q $'\033]4;15;#'

      # Validate remaining targets
      grep -qE '^foreground #[0-9a-fA-F]{6}$' "$GEN_DIR/kitty.conf"
      grep -qE '^color15 #[0-9a-fA-F]{6}$' "$GEN_DIR/kitty.conf"
      grep -qE '^background = #[0-9a-fA-F]{6}$' "$GEN_DIR/ghostty"
      grep -qE '^palette = 15=#[0-9a-fA-F]{6}$' "$GEN_DIR/ghostty"
      grep -q 'set -g status-bg ' "$GEN_DIR/tmux-colors.conf"
      grep -q '@define-color accent_color #' "$GEN_DIR/gtk3-colors.css"
      grep -q '@define-color accent_color #' "$GEN_DIR/gtk4-colors.css"
      grep -q '^\[ColorScheme\]$' "$GEN_DIR/qt6ct-colors.conf"
      python3 -c '
        import configparser, re, sys
        cp = configparser.ConfigParser()
        cp.read(sys.argv[1])
        for key in ("active_colors", "disabled_colors", "inactive_colors"):
            vals = [v.strip() for v in cp["ColorScheme"][key].split(",")]
            assert len(vals) == 21, f"{key}: expected 21 colors, got {len(vals)}"
            assert all(re.match(r"^#[0-9a-fA-F]{8}$", v) for v in vals), f"{key}: invalid color"
      ' "$GEN_DIR/qt6ct-colors.conf"
      grep -q -- '--zen-colors-primary:' "$GEN_DIR/zen-colors.css"

      # Validate btop theme target
      python3 -c '
        import re, sys
        text = open(sys.argv[1]).read()
        assert text.strip(), "btop.theme is empty"
        assert "{{" not in text and "}}" not in text, "btop.theme contains unrendered template placeholders"
        entries = {}
        for line in text.splitlines():
            s = line.strip()
            if not s or s.startswith("#"):
                continue
            m = re.match(r"^theme\[([a-z_]+)\]=\"(#[0-9a-fA-F]{6})\"$", s)
            assert m, f"invalid btop theme line: {s!r}"
            entries[m.group(1)] = m.group(2)
        required = {
            "main_bg", "main_fg", "title", "hi_fg",
            "selected_bg", "selected_fg", "inactive_fg",
            "graph_text", "meter_bg", "proc_misc",
            "cpu_box", "mem_box", "net_box", "proc_box", "div_line",
            "temp_start", "temp_mid", "temp_end",
            "cpu_start", "cpu_mid", "cpu_end",
            "free_start", "free_mid", "free_end",
            "cached_start", "cached_mid", "cached_end",
            "available_start", "available_mid", "available_end",
            "used_start", "used_mid", "used_end",
            "download_start", "download_mid", "download_end",
            "upload_start", "upload_mid", "upload_end",
            "process_start", "process_mid", "process_end",
        }
        missing = required - entries.keys()
        assert not missing, f"btop.theme missing keys: {sorted(missing)}"
      ' "$GEN_DIR/btop.theme"

      # Validate vtrgb Boot Console palette (3 rows x 16 integers in 0..255)
      python3 -c '
        import sys
        lines = [line.strip() for line in open(sys.argv[1]).read().splitlines() if line.strip()]
        assert len(lines) == 3, f"expected 3 lines, got {len(lines)}"
        for idx, line in enumerate(lines):
            parts = line.split(",")
            assert len(parts) == 16, f"line {idx}: expected 16 values, got {len(parts)}"
            for p in parts:
                assert p.isdigit() and 0 <= int(p) <= 255, f"line {idx}: invalid value {p!r}"
      ' "$GEN_DIR/vtrgb"

      # 4. Validate matugen-only CLI: rejects removed --palette flag and missing wallpaper
      if nixos-theme --palette nord -m dark "$ALT_WP" >/dev/null 2>&1; then
        echo "FAIL: removed --palette option should fail" >&2
        exit 1
      fi
      if nixos-theme --mode dark >/dev/null 2>&1; then
        echo "FAIL: missing wallpaper argument should fail" >&2
        exit 1
      fi

      # Ensure stale palette field in state.json is stripped on next run
      jq '. + {palette: "nord"}' "$STATE_ROOT/state.json" > "$STATE_ROOT/state.json.tmp"
      mv "$STATE_ROOT/state.json.tmp" "$STATE_ROOT/state.json"
      nixos-theme "$ALT_WP" dark tonal-spot
      jq -e '(has("palette") | not)' "$STATE_ROOT/state.json" >/dev/null
      jq -e '(has("palette") | not)' "$GEN_DIR/colors.json" >/dev/null

      touch $out
    ''
