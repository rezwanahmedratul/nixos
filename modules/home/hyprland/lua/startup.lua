local cfg = NIXOS_HYPR or {}
local dbus_update = cfg.dbusUpdateBin or "dbus-update-activation-environment"
local wl_paste = cfg.wlPasteBin or "wl-paste"
local cliphist = cfg.cliphistBin or "cliphist"
local quickshell = cfg.quickshellBin or "quickshell"
local sw_detect = cfg.softwareRenderDetectBin or ""
local auto_sw_fallback = cfg.autoSoftwareFallback ~= false
local desktop_shell = cfg.desktopShellPath or ""
local shell_env = cfg.shellEnv or {}

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function build_shell_env_exports()
  local keys = {}
  for k in pairs(shell_env) do
    table.insert(keys, k)
  end
  table.sort(keys)
  local lines = {}
  for _, k in ipairs(keys) do
    table.insert(lines, "export " .. k .. "=" .. shell_quote(shell_env[k]))
  end
  return table.concat(lines, "\n") .. (next(lines) and "\n" or "")
end

local function on_hyprland_start()
  local session = (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or "default"):gsub("[^%w_.-]", "_")
  local sw_fallback_cmd = ""
  if auto_sw_fallback and sw_detect ~= "" then
    sw_fallback_cmd = [[
(
  for _ in $(seq 1 12); do
    rc=0
    ]] .. shell_quote(sw_detect) .. [[ >/dev/null 2>&1 || rc=$?
    if [ "$rc" -eq 0 ]; then
      hyprctl eval "hl.config({ animations = { enabled = false }, decoration = { blur = { enabled = false }, shadow = { enabled = false } } })" >/dev/null 2>&1 || true
      break
    fi
    [ "$rc" -eq 1 ] && break
    sleep 0.5
  done
) >/dev/null 2>&1 &
]]
  end
  local cliphist_filter = "sh -c " .. shell_quote(
    shell_quote(wl_paste)
      .. " --list-types </dev/null 2>/dev/null | grep -qx 'x-kde-passwordManagerHint' && exit 0; exec "
      .. shell_quote(cliphist)
      .. " store"
  )
  local script = [[
runtime="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export XDG_RUNTIME_DIR="$runtime"
marker="$runtime/nixos-hypr-start-]] .. session .. [[.done"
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
]] .. build_shell_env_exports() .. sw_fallback_cmd .. shell_quote(dbus_update) .. [[ --systemd --all >/dev/null 2>&1 || true
systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE XDG_CURRENT_DESKTOP XDG_SESSION_TYPE XDG_SESSION_DESKTOP NIXOS_OZONE_WL ELECTRON_OZONE_PLATFORM_HINT QT_QPA_PLATFORM GDK_BACKEND >/dev/null 2>&1 || true
]] .. shell_quote(wl_paste) .. [[ --type text --watch ]] .. cliphist_filter .. [[ >/dev/null 2>&1 &
]] .. shell_quote(wl_paste) .. [[ --type image --watch ]] .. cliphist_filter .. [[ >/dev/null 2>&1 &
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
