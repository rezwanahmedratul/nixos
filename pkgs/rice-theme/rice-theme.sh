#!/usr/bin/env bash
set -euo pipefail

SHARE_DIR="${RICE_THEME_SHARE_DIR:-@shareDir@}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/nixos-rice"
GENERATED_DIR="$STATE_DIR/generated"
STATE_JSON="$STATE_DIR/state.json"

usage() {
  cat <<'USAGE'
Usage: rice-theme <wallpaper> [mode] [scheme]
       rice-theme [-m|--mode <dark|light>] [-t|--scheme <scheme>] <wallpaper>

Extract a Material You palette from <wallpaper> via matugen and update the
nixos-rice Runtime Layer under $XDG_STATE_HOME/nixos-rice/.

Schemes:
  tonal-spot (default), vibrant, expressive, fidelity, content,
  neutral, monochrome, rainbow, fruit-salad (with optional scheme- prefix)
USAGE
}

raw_wallpaper=""
raw_mode=""
raw_scheme=""
positional=()

while [ "$#" -gt 0 ]; do
  case "$1" in
    -h | --help)
      usage
      exit 0
      ;;
    -m | --mode)
      [ "$#" -ge 2 ] || { echo "rice-theme: missing value for $1" >&2; exit 1; }
      raw_mode="$2"
      shift 2
      ;;
    -t | --type | --scheme)
      [ "$#" -ge 2 ] || { echo "rice-theme: missing value for $1" >&2; exit 1; }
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
      echo "rice-theme: unknown option: $1" >&2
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
  echo "rice-theme: too many positional arguments" >&2
  usage >&2
  exit 1
fi

if [ -z "$raw_wallpaper" ]; then
  echo "rice-theme: <wallpaper> is required" >&2
  usage >&2
  exit 1
fi

if [ ! -f "$raw_wallpaper" ]; then
  echo "rice-theme: wallpaper file not found: $raw_wallpaper" >&2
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
    echo "rice-theme: invalid mode '$mode' (expected 'dark' or 'light')" >&2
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
    echo "rice-theme: invalid scheme '$scheme'" >&2
    exit 1
    ;;
esac
matugen_scheme="scheme-$scheme"

mkdir -p "$STATE_DIR" "$GENERATED_DIR"

exec 9>"$STATE_DIR/.theme.lock"
flock 9

stage_dir="$(mktemp -d)"
cleanup() {
  rm -rf "$stage_dir"
}
trap cleanup EXIT

matugen image "$wallpaper" \
  -m "$mode" \
  -t "$matugen_scheme" \
  --source-color-index 0 \
  --config "$SHARE_DIR/config.toml" \
  --prefix "$stage_dir" \
  --quiet

jq --arg wp "$wallpaper" --arg mode "$mode" --arg scheme "$scheme" '
  (if $mode == "dark" then .light else .dark end) as $alt
  | {
      mode: $mode,
      isDarkMode: ($mode == "dark"),
      scheme: $scheme,
      wallpaper: $wp,
      colors: (.colors + {
        altSurface: $alt.surface,
        altPrimary: $alt.primary,
        altSecondary: $alt.secondary,
        altTertiary: $alt.tertiary,
        altFgSurface: $alt.fgSurface
      })
    }
' "$stage_dir/colors.json" > "$stage_dir/colors.json.enriched"
mv "$stage_dir/colors.json.enriched" "$stage_dir/colors.json"

jq -n --arg wp "$wallpaper" --arg mode "$mode" --arg scheme "$scheme" '{
  wallpaper: $wp,
  mode: $mode,
  scheme: $scheme
}' > "$stage_dir/state.json"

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

for target in "${TARGETS[@]}"; do
  write_target "$stage_dir/$target" "$GENERATED_DIR/$target"
done

write_target "$stage_dir/state.json" "$STATE_JSON"
ln -sfn "$wallpaper" "$STATE_DIR/current-wallpaper"

flock -u 9

# Best-effort live reload hooks (no-op safely when headless or tools absent)
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ] && command -v hyprctl >/dev/null 2>&1; then
  read -r p_hex t_hex ov_hex sh_hex < <(
    jq -r '[.colors.primary, .colors.tertiary, .colors.outlineVariant, .colors.shadow] | map(ltrimstr("#")) | @tsv' "$GENERATED_DIR/colors.json"
  )
  hyprctl eval "hl.config({ general = { col = { active_border = { colors = { 'rgba(${p_hex}ff)', 'rgba(${t_hex}ff)' }, angle = 45 }, inactive_border = 'rgba(${ov_hex}ff)' } }, decoration = { shadow = { color = 'rgba(${sh_hex}ee)' } } })" >/dev/null 2>&1 || true
fi

uid="$(id -u)"
pkill -u "$uid" -USR1 kitty >/dev/null 2>&1 || true
pkill -u "$uid" -USR2 ghostty >/dev/null 2>&1 || true
pkill -u "$uid" -USR1 nvim >/dev/null 2>&1 || true

if command -v tmux >/dev/null 2>&1 && tmux list-sessions >/dev/null 2>&1; then
  tmux source-file "$GENERATED_DIR/tmux-colors.conf" >/dev/null 2>&1 || true
  while IFS= read -r client; do
    [ -n "$client" ] && tmux refresh-client -t "$client" >/dev/null 2>&1 || true
  done < <(tmux list-clients -F '#{client_name}' 2>/dev/null || true)
fi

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

if [ -z "${NIX_BUILD_TOP:-}" ] && [ -d /dev/pts ]; then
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
