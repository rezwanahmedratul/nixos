{
  lib,
  pkgs,
  self,
  osConfig ? null,
  ...
}: let
  stateCfg = self.lib.state;
  hasOsTheme = osConfig != null && osConfig ? nixos && osConfig.nixos ? theme;
  defaultWallpaper =
    if hasOsTheme
    then toString osConfig.nixos.theme.wallpaper
    else "${../../assets/wallpapers}/tree.png";
  defaultMode =
    if hasOsTheme
    then osConfig.nixos.theme.mode
    else "dark";
  defaultScheme =
    if hasOsTheme
    then osConfig.nixos.theme.scheme
    else "tonal-spot";

  seedScript = pkgs.writeShellScript "nixos-rice-theme-seed" ''
    set -euo pipefail

    STATE_DIR="${stateCfg.rootExpr}"
    GENERATED_DIR="$STATE_DIR/${stateCfg.subdirs.generated}"
    STATE_JSON="$STATE_DIR/${stateCfg.files.stateJson}"
    CURRENT_WALLPAPER="$STATE_DIR/${stateCfg.files.currentWallpaper}"

    DEFAULT_WP=${lib.escapeShellArg defaultWallpaper}
    DEFAULT_MODE=${lib.escapeShellArg defaultMode}
    DEFAULT_SCHEME=${lib.escapeShellArg defaultScheme}

    ${pkgs.coreutils}/bin/mkdir -p "$STATE_DIR" "$GENERATED_DIR"

    TARGETS=(
      colors.json
      hyprland-colors.lua
      alacritty.toml
      kitty.conf
      ghostty
      osc-colors.sh
      tmux-colors.conf
      nixvim-colors.lua
      gtk3-colors.css
      gtk4-colors.css
      qt6ct-colors.conf
      zen-colors.css
    )

    if [ ! -f "$STATE_JSON" ] || [ -L "$STATE_JSON" ]; then
      ${pkgs.coreutils}/bin/rm -f "$STATE_JSON"
      exec ${pkgs.rice-theme}/bin/rice-theme "$DEFAULT_WP" "$DEFAULT_MODE" "$DEFAULT_SCHEME"
    fi

    needs_generate=0
    if [ ! -e "$CURRENT_WALLPAPER" ]; then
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

      exec ${pkgs.rice-theme}/bin/rice-theme "$wp" "$mode" "$scheme"
    fi
  '';
in {
  home.packages = [pkgs.rice-theme];

  home.activation.nixosRiceThemeSeed = lib.hm.dag.entryAfter ["writeBoundary"] ''
    run ${seedScript}
  '';
}
