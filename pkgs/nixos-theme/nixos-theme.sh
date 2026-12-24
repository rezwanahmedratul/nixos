#!/usr/bin/env bash
set -euo pipefail

SHARE_DIR="${NIXOS_THEME_SHARE_DIR:-@shareDir@}"
STATE_DIR="@stateRootExpr@"
GENERATED_DIR="$STATE_DIR/@generatedSubdir@"
STATE_JSON="$STATE_DIR/@stateJsonFile@"
CURRENT_WALLPAPER_LINK="$STATE_DIR/@currentWallpaperFile@"

TARGETS=(@generatedTargets@)

raw_wallpaper=""
raw_mode=""
raw_scheme=""
wallpaper=""
mode=""
scheme=""
matugen_scheme=""
stage_dir=""

usage() {
  cat <<'USAGE'
Usage: nixos-theme <wallpaper> [mode] [scheme]
       nixos-theme [-m|--mode <dark|light>] [-t|--scheme <scheme>] <wallpaper>

Extract a Material You palette from <wallpaper> via matugen and update the
nixos Runtime Layer under $XDG_STATE_HOME/nixos/.

Schemes:
  tonal-spot (default), vibrant, expressive, fidelity, content,
  neutral, monochrome, rainbow, fruit-salad (with optional scheme- prefix)
USAGE
}

cleanup() {
  if [ -n "$stage_dir" ]; then
    rm -rf "$stage_dir"
  fi
}

parse_args() {
  local positional=()

  while [ "$#" -gt 0 ]; do
    case "$1" in
      -h | --help)
        usage
        exit 0
        ;;
      -m | --mode)
        [ "$#" -ge 2 ] || { echo "nixos-theme: missing value for $1" >&2; exit 1; }
        raw_mode="$2"
        shift 2
        ;;
      -t | --type | --scheme)
        [ "$#" -ge 2 ] || { echo "nixos-theme: missing value for $1" >&2; exit 1; }
        raw_scheme="$2"
        shift 2
        ;;
      --)
        shift
        while [ "$#" -gt 0 ]; do
          positional+=("$1")
          shift
        done
        ;;
      -*)
        echo "nixos-theme: unknown option: $1" >&2
        usage >&2
        exit 1
        ;;
      *)
        positional+=("$1")
        shift
        ;;
    esac
  done

  if [ "${#positional[@]}" -ge 1 ]; then
    raw_wallpaper="${positional[0]}"
  fi
  if [ -z "$raw_mode" ] && [ "${#positional[@]}" -ge 2 ]; then
    raw_mode="${positional[1]}"
  fi
  if [ -z "$raw_scheme" ] && [ "${#positional[@]}" -ge 3 ]; then
    raw_scheme="${positional[2]}"
  fi
  if [ "${#positional[@]}" -gt 3 ]; then
    echo "nixos-theme: too many positional arguments" >&2
    usage >&2
    exit 1
  fi
}

resolve_inputs() {
  if [ -z "$raw_wallpaper" ]; then
    echo "nixos-theme: <wallpaper> is required" >&2
    usage >&2
    exit 1
  fi
  if [ ! -f "$raw_wallpaper" ]; then
    echo "nixos-theme: wallpaper file not found: $raw_wallpaper" >&2
    exit 1
  fi
  wallpaper="$(readlink -f -- "$raw_wallpaper")"

  if [ -z "$raw_mode" ] && [ -f "$STATE_JSON" ]; then
    raw_mode="$(jq -r '.mode // empty' "$STATE_JSON" 2>/dev/null || true)"
  fi
  mode="${raw_mode:-dark}"

  case "$mode" in
    dark | light) ;;
    *)
      echo "nixos-theme: invalid mode '$mode' (expected 'dark' or 'light')" >&2
      exit 1
      ;;
  esac

  if [ -z "$raw_scheme" ] && [ -f "$STATE_JSON" ]; then
    raw_scheme="$(jq -r '.scheme // empty' "$STATE_JSON" 2>/dev/null || true)"
  fi
  scheme="${raw_scheme:-tonal-spot}"
  scheme="${scheme#scheme-}"

  case "$scheme" in
    tonal-spot | vibrant | expressive | fidelity | content | neutral | monochrome | rainbow | fruit-salad) ;;
    *)
      echo "nixos-theme: invalid scheme '$scheme'" >&2
      exit 1
      ;;
  esac

  matugen_scheme="scheme-$scheme"
}

enrich_colors_and_state() {
  jq --arg wp "$wallpaper" --arg mode "$mode" --arg scheme "$scheme" '
    (if $mode == "dark" then .light else .dark end) as $alt
    | (if $mode == "dark" then {
        success: "#b5ccba",
        fgSuccess: "#213528",
        successContainer: "#374b3e",
        fgSuccessContainer: "#d1e9d6"
      } else {
        success: "#356847",
        fgSuccess: "#ffffff",
        successContainer: "#b6f1c5",
        fgSuccessContainer: "#0c2013"
      } end) as $semantic
    | {
        mode: $mode,
        isDarkMode: ($mode == "dark"),
        scheme: $scheme,
        wallpaper: $wp,
        colors: (.colors + $semantic + {
          altSurface: $alt.surface,
          altPrimary: $alt.primary,
          altSecondary: $alt.secondary,
          altTertiary: $alt.tertiary,
          altFgSurface: $alt.fgSurface
        })
      }
  ' "$stage_dir/colors.json" > "$stage_dir/colors.json.enriched"
  mv "$stage_dir/colors.json.enriched" "$stage_dir/colors.json"

  if [ -f "$STATE_JSON" ] && jq -e 'type == "object"' "$STATE_JSON" >/dev/null 2>&1; then
    jq --arg wp "$wallpaper" --arg mode "$mode" --arg scheme "$scheme" '
      . + {wallpaper: $wp, mode: $mode, scheme: $scheme} | del(.palette)
    ' "$STATE_JSON" > "$stage_dir/state.json"
  else
    jq -n --arg wp "$wallpaper" --arg mode "$mode" --arg scheme "$scheme" '{
      wallpaper: $wp,
      mode: $mode,
      scheme: $scheme
    }' > "$stage_dir/state.json"
  fi
}

stage_matugen_outputs() {
  stage_dir="$(mktemp -d)"

  matugen image "$wallpaper" \
    -m "$mode" \
    -t "$matugen_scheme" \
    --source-color-index 0 \
    --config "$SHARE_DIR/config.toml" \
    --prefix "$stage_dir" \
    --quiet

  enrich_colors_and_state
}

write_target() {
  local src="$1"
  local dst="$2"
  if [ -f "$dst" ] && [ ! -L "$dst" ]; then
    chmod 0644 "$dst" 2>/dev/null || true
    cat "$src" > "$dst"
  else
    rm -f "$dst"
    install -m 0644 "$src" "$dst"
  fi
}

commit_outputs() {
  mkdir -p "$STATE_DIR" "$GENERATED_DIR"

  exec 9>"$STATE_DIR/.theme.lock"
  flock 9

  stage_matugen_outputs

  local target
  for target in "${TARGETS[@]}"; do
    write_target "$stage_dir/$target" "$GENERATED_DIR/$target"
  done

  write_target "$stage_dir/state.json" "$STATE_JSON"
  ln -sfn "$wallpaper" "$CURRENT_WALLPAPER_LINK"

  flock -u 9
}

notify_hyprland() {
  if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
    local p_hex t_hex ov_hex sh_hex
    read -r p_hex t_hex ov_hex sh_hex < <(
      jq -r '[.colors.primary, .colors.tertiary, .colors.outlineVariant, .colors.shadow] | map(ltrimstr("#")) | @tsv' "$GENERATED_DIR/colors.json"
    )
    hyprctl eval "hl.config({ general = { col = { active_border = { colors = { 'rgba(${p_hex}ff)', 'rgba(${t_hex}ff)' }, angle = 45 }, inactive_border = 'rgba(${ov_hex}ff)' } }, decoration = { shadow = { color = 'rgba(${sh_hex}ee)' } } })" >/dev/null 2>&1 || true
  fi
}

notify_terminals() {
  local uid
  uid="$(id -u)"
  pkill -u "$uid" -USR1 kitty >/dev/null 2>&1 || true
  pkill -u "$uid" -USR2 ghostty >/dev/null 2>&1 || true
  pkill -u "$uid" -USR1 nvim >/dev/null 2>&1 || true

  if command -v tmux >/dev/null 2>&1 && tmux list-sessions >/dev/null 2>&1; then
    tmux source-file "$GENERATED_DIR/tmux-colors.conf" >/dev/null 2>&1 || true
    local client
    while IFS= read -r client; do
      [ -n "$client" ] && tmux refresh-client -t "$client" >/dev/null 2>&1 || true
    done < <(tmux list-clients -F '#{client_name}' 2>/dev/null || true)
  fi
}

notify_gtk() {
  local gtk_scheme gtk_theme
  if [ "$mode" = "light" ]; then
    gtk_scheme="prefer-light"
    gtk_theme="adw-gtk3"
  else
    gtk_scheme="prefer-dark"
    gtk_theme="adw-gtk3-dark"
  fi

  if command -v gsettings >/dev/null 2>&1; then
    gsettings set org.gnome.desktop.interface color-scheme "$gtk_scheme" >/dev/null 2>&1 || true
    gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme" >/dev/null 2>&1 || true
  fi

  if command -v dconf >/dev/null 2>&1; then
    dconf write /org/gnome/desktop/interface/color-scheme "'$gtk_scheme'" >/dev/null 2>&1 || true
  fi
}

replay_osc() {
  if [ -z "${NIX_BUILD_TOP:-}" ] && [ -d /dev/pts ]; then
    local osc_payload pts
    osc_payload="$(sh "$GENERATED_DIR/osc-colors.sh" 2>/dev/null || true)"
    if [ -n "$osc_payload" ]; then
      for pts in /dev/pts/[0-9]*; do
        if [ -c "$pts" ] && [ -O "$pts" ] && [ -w "$pts" ]; then
          timeout 0.1 bash -c 'printf "%s" "$1" > "$2"' _ "$osc_payload" "$pts" >/dev/null 2>&1 &
        fi
      done
      wait 2>/dev/null || true
    fi
  fi
}

stage_console_palette() {
  local console_dir="${NIXOS_CONSOLE_STAGE_DIR:-/var/lib/nixos-console}"
  if [ -n "${NIX_BUILD_TOP:-}" ] && [ -z "${NIXOS_CONSOLE_STAGE_DIR:-}" ]; then
    return 0
  fi
  if [ -d "$console_dir" ] && [ ! -L "$console_dir" ] && [ -w "$console_dir" ] && [ -f "$GENERATED_DIR/vtrgb" ]; then
    local tmp_vtrgb
    if tmp_vtrgb="$(mktemp "$console_dir/.vtrgb.XXXXXX" 2>/dev/null)"; then
      if cp "$GENERATED_DIR/vtrgb" "$tmp_vtrgb" 2>/dev/null && chmod 0644 "$tmp_vtrgb" 2>/dev/null; then
        mv -f "$tmp_vtrgb" "$console_dir/vtrgb" 2>/dev/null || rm -f "$tmp_vtrgb"
      else
        rm -f "$tmp_vtrgb"
      fi
    fi
  fi
}

notify_vicinae() {
  if command -v vicinae >/dev/null 2>&1; then
    vicinae theme set matugen >/dev/null 2>&1 || true
  fi
}

main() {
  trap cleanup EXIT
  parse_args "$@"
  resolve_inputs
  commit_outputs
  stage_console_palette

  # Best-effort live reload hooks (no-op safely when headless or tools absent)
  notify_hyprland
  notify_terminals
  notify_gtk
  notify_vicinae
  replay_osc
}

main "$@"
