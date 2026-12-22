local cfg = NIXOS_HYPR or {}
local dbus_update = cfg.dbusUpdateBin or "dbus-update-activation-environment"
local wl_paste = cfg.wlPasteBin or "wl-paste"
local cliphist = cfg.cliphistBin or "cliphist"
local quickshell = cfg.quickshellBin or "quickshell"
local desktop_shell = cfg.desktopShellPath or ""
local nixos_theme = cfg.nixosThemeBin or "nixos-theme"
local wallpaper_dir = cfg.wallpaperDir or ""
local fallback_wallpaper_dir = cfg.fallbackWallpaperDir or ""
local curl_bin = cfg.curlBin or "curl"
local zenity_bin = cfg.zenityBin or "zenity"
local ydotool_bin = cfg.ydotoolBin or "ydotool"
local power_backend = cfg.powerBackend or "none"
local blur_env = cfg.blurEnable ~= false and "1" or "0"
local shadow_env = cfg.shadowEnable ~= false and "1" or "0"
local anim_env = cfg.animationsEnable ~= false and "1" or "0"

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function on_hyprland_start()
  local session = (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "default"):gsub("[^%w_.-]", "_")
  local script = [[
runtime="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export XDG_RUNTIME_DIR="$runtime"
marker="$runtime/nixos-desktop-hypr-start-]] .. session .. [[.done"
[ -e "$marker" ] && exit 0

for _ in $(seq 1 200); do
  if [ -n "${WAYLAND_DISPLAY:-}" ] && [ -S "$runtime/$WAYLAND_DISPLAY" ]; then
    break
  fi
  for sock in "$runtime"/wayland-[0-9]*; do
    [ -S "$sock" ] || continue
    export WAYLAND_DISPLAY="$(basename "$sock")"
    break 2
  done
  sleep 0.05
done

if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hypr_sock="$runtime/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock"
  for _ in $(seq 1 200); do
    [ -S "$hypr_sock" ] && break
    sleep 0.05
  done
fi

touch "$marker"
]] .. shell_quote(dbus_update) .. [[ --systemd --all >/dev/null 2>&1 || true
systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP NIXOS_OZONE_WL ELECTRON_OZONE_PLATFORM_HINT QT_QPA_PLATFORM GDK_BACKEND >/dev/null 2>&1 || true
]] .. shell_quote(wl_paste) .. [[ --type text --watch ]] .. shell_quote(cliphist) .. [[ store >/dev/null 2>&1 &
]] .. shell_quote(wl_paste) .. [[ --type image --watch ]] .. shell_quote(cliphist) .. [[ store >/dev/null 2>&1 &
export NIXOS_THEME_BIN=]] .. shell_quote(nixos_theme) .. [[

export NIXOS_WALLPAPER_DIR=]] .. shell_quote(wallpaper_dir) .. [[

export NIXOS_FALLBACK_WALLPAPER_DIR=]] .. shell_quote(fallback_wallpaper_dir) .. [[

export NIXOS_CURL_BIN=]] .. shell_quote(curl_bin) .. [[

export NIXOS_ZENITY_BIN=]] .. shell_quote(zenity_bin) .. [[

export NIXOS_YDOTOOL_BIN=]] .. shell_quote(ydotool_bin) .. [[

export NIXOS_HYPR_BLUR=]] .. shell_quote(blur_env) .. [[

export NIXOS_HYPR_SHADOW=]] .. shell_quote(shadow_env) .. [[

export NIXOS_HYPR_ANIMATIONS=]] .. shell_quote(anim_env) .. [[

export NIXOS_POWER_BACKEND=]] .. shell_quote(power_backend) .. [[

if [ -f "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/shell.qml" ]; then
  ]] .. shell_quote(quickshell) .. [[ -n >/dev/null 2>&1 &
elif [ -n ]] .. shell_quote(desktop_shell) .. [[ ] && [ -f ]] .. shell_quote(desktop_shell .. "/shell.qml") .. [[ ]; then
  ]] .. shell_quote(quickshell) .. [[ -n -p ]] .. shell_quote(desktop_shell .. "/shell.qml") .. [[ >/dev/null 2>&1 &
fi
]]
  hl.exec_cmd("sh -lc " .. shell_quote(script))
end

if hl and hl.on then
  hl.on("hyprland.start", on_hyprland_start)
end
