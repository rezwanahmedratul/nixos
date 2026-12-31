{
  config,
  lib,
  pkgs,
  self,
  ...
}: let
  stateCfg = self.lib.state;
  themeCfg = config.desktop.host.theme;
  defaultWallpaper = themeCfg.wallpaper;
  defaultMode = themeCfg.mode;
  defaultScheme = themeCfg.scheme;

  seedScript = pkgs.writeShellScript "nixos-theme-seed" ''
    set -euo pipefail

    STATE_DIR="${stateCfg.rootExpr}"
    GENERATED_DIR="$STATE_DIR/${stateCfg.subdirs.generated}"
    STATE_JSON="$STATE_DIR/${stateCfg.files.stateJson}"
    CURRENT_WALLPAPER="$STATE_DIR/${stateCfg.files.currentWallpaper}"
    VERSION_STAMP="$STATE_DIR/.theme-engine-version"
    THEME_SHARE_DIR=${lib.escapeShellArg "${pkgs.nixos-theme}/share/nixos-theme"}

    DEFAULT_WP=${lib.escapeShellArg defaultWallpaper}
    DEFAULT_MODE=${lib.escapeShellArg defaultMode}
    DEFAULT_SCHEME=${lib.escapeShellArg defaultScheme}

    ${pkgs.coreutils}/bin/mkdir -p "$STATE_DIR" "$GENERATED_DIR"

    TARGETS=(${lib.concatStringsSep " " (map lib.escapeShellArg stateCfg.generatedTargets)})

    if [ ! -f "$STATE_JSON" ] || [ -L "$STATE_JSON" ]; then
      ${pkgs.coreutils}/bin/rm -f "$STATE_JSON"
      exec ${pkgs.nixos-theme}/bin/nixos-theme "$DEFAULT_WP" "$DEFAULT_MODE" "$DEFAULT_SCHEME"
    fi

    needs_generate=0
    if [ ! -e "$CURRENT_WALLPAPER" ]; then
      needs_generate=1
    fi
    if [ ! -f "$VERSION_STAMP" ] || [ "$(${pkgs.coreutils}/bin/cat "$VERSION_STAMP" 2>/dev/null || true)" != "$THEME_SHARE_DIR" ]; then
      needs_generate=1
    fi
    for target in "''${TARGETS[@]}"; do
      p="$GENERATED_DIR/$target"
      if [ ! -f "$p" ] || [ -L "$p" ]; then
        needs_generate=1
        break
      fi
    done

    if [ "$needs_generate" -eq 1 ]; then
      wp="$(${pkgs.jq}/bin/jq -r '.wallpaper // empty' "$STATE_JSON" 2>/dev/null || true)"
      mode="$(${pkgs.jq}/bin/jq -r '.mode // empty' "$STATE_JSON" 2>/dev/null || true)"
      scheme="$(${pkgs.jq}/bin/jq -r '.scheme // empty' "$STATE_JSON" 2>/dev/null || true)"

      if [ -z "$wp" ] || [ ! -f "$wp" ]; then
        wp="$DEFAULT_WP"
      fi
      mode="''${mode:-$DEFAULT_MODE}"
      scheme="''${scheme:-$DEFAULT_SCHEME}"

      exec ${pkgs.nixos-theme}/bin/nixos-theme "$wp" "$mode" "$scheme"
    fi
  '';
in {
  home.packages = [pkgs.nixos-theme];

  home.activation.nixosDesktopThemeSeed = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${seedScript}
  '';
}
