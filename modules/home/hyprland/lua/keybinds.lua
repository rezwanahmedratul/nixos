local cfg = NIXOS_HYPR or {}
local mod = "SUPER"
local terminal = cfg.terminal or "alacritty"

local function exec_bind(keys, cmd, desc, opts)
  local bind_opts = opts or {}
  bind_opts.description = desc
  hl.bind(keys, hl.dsp.exec_cmd(cmd), bind_opts)
end

local function shell_ipc(target, fn)
  return "qs ipc call " .. target .. " " .. fn
end

-- Applications & utilities
exec_bind(mod .. " + RETURN", terminal, "Terminal")
exec_bind(mod .. " + B", "zen-beta", "Zen Browser")
exec_bind(mod .. " + F", "nautilus", "Files (Nautilus)")
exec_bind(mod .. " + Y", terminal .. " -e yazi", "Files (Yazi)")
exec_bind(mod .. " + ALT + M", "pavucontrol", "Audio Control")
exec_bind(mod .. " + ALT + C", "pkill hyprpicker || hyprpicker -a", "Color Picker")

-- Screenshots, OCR, and screen recording
exec_bind("PRINT", shell_ipc("capture", "region"), "Screenshot Capture Overlay")
exec_bind(mod .. " + S", shell_ipc("capture", "region"), "Screenshot Capture Overlay")
exec_bind(mod .. " + SHIFT + S", shell_ipc("capture", "screen"), "Screenshot Output")
exec_bind(mod .. " + SHIFT + Z", shell_ipc("capture", "region"), "Screenshot Capture Overlay")
exec_bind(mod .. " + SHIFT + A", shell_ipc("capture", "text"), "OCR Region")
exec_bind(mod .. " + CTRL + R", shell_ipc("capture", "record"), "Screen Recorder Toggle")

-- Desktop Shell & session IPC (collision-free)
local use_vicinae = (cfg.launcherProvider or "quickshell") == "vicinae"
local launcher_toggle = use_vicinae and "vicinae toggle" or shell_ipc("launcher", "toggle")
local clipboard_toggle = use_vicinae
  and "vicinae 'vicinae://launch/clipboard/history?toggle=true'"
  or shell_ipc("launcher", "clipboard")
local emoji_toggle = use_vicinae
  and "vicinae 'vicinae://extensions/vicinae/vicinae/search-emojis'"
  or shell_ipc("launcher", "emoji")

exec_bind("ALT + SPACE", launcher_toggle, "Unified Launcher")
exec_bind(mod .. " + SHIFT + RETURN", launcher_toggle, "Unified Launcher")
exec_bind(mod .. " + ESCAPE", shell_ipc("session", "toggle"), "Session / Power Screen")
exec_bind(mod .. " + CTRL + V", clipboard_toggle, "Clipboard History")
exec_bind(mod .. " + E", emoji_toggle, "Emoji Picker")
exec_bind(mod .. " + TAB", shell_ipc("overview", "toggle"), "Window Overview")
exec_bind(mod .. " + C", shell_ipc("controlCenter", "toggle"), "Control Center")
exec_bind(mod .. " + M", shell_ipc("notifications", "toggle"), "Notifications")
exec_bind(mod .. " + SHIFT + N", shell_ipc("notifications", "toggleDnd"), "Toggle Do Not Disturb")
exec_bind(mod .. " + CTRL + COMMA", shell_ipc("notifications", "toggleKeyboard"), "Notification Keyboard Mode")
exec_bind(mod .. " + SHIFT + W", shell_ipc("wallpaper", "toggle"), "Wallpaper Picker")
exec_bind(mod .. " + CTRL + W", shell_ipc("wallhaven", "toggle"), "Wallhaven Browser")
exec_bind(mod .. " + ALT + W", shell_ipc("wallpaper", "next"), "Next Wallpaper")
exec_bind(mod .. " + CTRL + L", "qylock-lock", "Lockscreen")
exec_bind(mod .. " + CTRL + I", shell_ipc("idle", "toggleStayAwake"), "Stay Awake Toggle")
exec_bind(mod .. " + CTRL + G", shell_ipc("lidGuard", "toggle"), "Lid Guard Toggle")
-- SUPER + K is Vi focus up; bind cheatsheet to SUPER + CTRL + K to avoid collision.
exec_bind(mod .. " + CTRL + K", shell_ipc("keybinds", "toggle"), "Keybindings Cheatsheet")

-- Power / Session actions
exec_bind(mod .. " + ALT + 0", "nixos-reload-shell", "Reload Desktop Shell & Hyprland")
exec_bind(mod .. " + ALT + P", "systemctl poweroff", "Power Off")
exec_bind(mod .. " + ALT + R", "systemctl reboot", "Reboot")

-- Window management & layout (dwindle + groups)
hl.bind(mod .. " + X", hl.dsp.window.close(), { description = "Close Active Window" })
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Fullscreen" })
hl.bind(mod .. " + CTRL + F", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle Floating" })
hl.bind(mod .. " + ALT + F", hl.dsp.exec_raw("workspaceopt allfloat"), { description = "Float All Windows" })
hl.bind(mod .. " + P", hl.dsp.window.pseudo({ action = "toggle" }), { description = "Pseudo Tile" })
hl.bind(mod .. " + SHIFT + I", hl.dsp.layout("togglesplit"), { description = "Toggle Split" })
hl.bind(mod .. " + ALT + G", hl.dsp.group.toggle(), { description = "Toggle Window Group" })
hl.bind(mod .. " + SHIFT + C", hl.dsp.exit(), { description = "Exit Hyprland" })

-- Focus, move, and swap (Vi H/J/K/L + Arrow keys)
local dirs = {
  { key = "H", arrow = "LEFT", dir = "left" },
  { key = "J", arrow = "DOWN", dir = "down" },
  { key = "K", arrow = "UP", dir = "up" },
  { key = "L", arrow = "RIGHT", dir = "right" },
}

for _, d in ipairs(dirs) do
  hl.bind(mod .. " + " .. d.key, hl.dsp.focus({ direction = d.dir }), { description = "Focus " .. d.dir })
  hl.bind(mod .. " + " .. d.arrow, hl.dsp.focus({ direction = d.dir }), { description = "Focus " .. d.dir })

  hl.bind(mod .. " + SHIFT + " .. d.key, hl.dsp.window.move({ direction = d.dir }), { description = "Move Window " .. d.dir })
  hl.bind(mod .. " + SHIFT + " .. d.arrow, hl.dsp.window.move({ direction = d.dir }), { description = "Move Window " .. d.dir })

  hl.bind(mod .. " + ALT + " .. d.key, hl.dsp.window.swap({ direction = d.dir }), { description = "Swap Window " .. d.dir })
  hl.bind(mod .. " + ALT + " .. d.arrow, hl.dsp.window.swap({ direction = d.dir }), { description = "Swap Window " .. d.dir })
end

-- Resize active window (- / = width, + Shift height)
hl.bind(mod .. " + MINUS", hl.dsp.window.resize({ x = -60, y = 0, relative = true }), { description = "Shrink Width", repeating = true })
hl.bind(mod .. " + EQUAL", hl.dsp.window.resize({ x = 60, y = 0, relative = true }), { description = "Grow Width", repeating = true })
hl.bind(mod .. " + SHIFT + MINUS", hl.dsp.window.resize({ x = 0, y = -60, relative = true }), { description = "Shrink Height", repeating = true })
hl.bind(mod .. " + SHIFT + EQUAL", hl.dsp.window.resize({ x = 0, y = 60, relative = true }), { description = "Grow Height", repeating = true })

-- Workspaces 1..10
for i = 1, 10 do
  local key = tostring(i % 10)
  hl.bind(mod .. " + " .. key, hl.dsp.focus({ workspace = i }), { description = "Workspace " .. i })
  hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }), { description = "Move to Workspace " .. i })
end

-- Special workspace
hl.bind(mod .. " + SPACE", hl.dsp.workspace.toggle_special(), { description = "Toggle Special Workspace" })
hl.bind(mod .. " + SHIFT + SPACE", hl.dsp.window.move({ workspace = "special" }), { description = "Move to Special Workspace" })

-- Workspace relative navigation & mouse wheel
hl.bind(mod .. " + CTRL + LEFT", hl.dsp.focus({ workspace = "e-1" }), { description = "Previous Workspace" })
hl.bind(mod .. " + CTRL + RIGHT", hl.dsp.focus({ workspace = "e+1" }), { description = "Next Workspace" })
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { description = "Next Workspace" })
hl.bind(mod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }), { description = "Previous Workspace" })

-- Window cycling (single bind combining cycle_next + bring_to_top)
hl.bind("ALT + TAB", function()
  hl.dispatch(hl.dsp.window.cycle_next())
  hl.dispatch(hl.dsp.window.bring_to_top())
end, { description = "Cycle Windows" })

hl.bind("ALT + SHIFT + TAB", function()
  hl.dispatch(hl.dsp.window.cycle_next("prev"))
  hl.dispatch(hl.dsp.window.bring_to_top())
end, { description = "Cycle Windows Reverse" })

-- Mouse move / resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Move Window" })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize Window" })

-- Hardware media, brightness, and CapsLock OSD keys (locked + repeating where continuous)
exec_bind("Caps_Lock", "sleep 0.05 && " .. shell_ipc("osd", "showCapsLock") .. " >/dev/null 2>&1 || true", "Caps Lock OSD", { locked = true, release = true, non_consuming = true })
exec_bind("XF86AudioRaiseVolume", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Up", { locked = true, repeating = true })
exec_bind("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Down", { locked = true, repeating = true })
exec_bind("XF86MonBrightnessUp", "brightnessctl -c backlight -n1 set 1%+ && " .. shell_ipc("osd", "showBrightness") .. " >/dev/null 2>&1 || true", "Brightness Up", { locked = true, repeating = true })
exec_bind("XF86MonBrightnessDown", "brightnessctl -c backlight -n1 set 1%- && " .. shell_ipc("osd", "showBrightness") .. " >/dev/null 2>&1 || true", "Brightness Down", { locked = true, repeating = true })

exec_bind("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Mute Toggle", { locked = true })
exec_bind("XF86AudioMicMute", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", "Mic Mute Toggle", { locked = true })
exec_bind("XF86AudioPlay", "playerctl play-pause", "Play / Pause", { locked = true })
exec_bind("XF86AudioPause", "playerctl play-pause", "Play / Pause", { locked = true })
exec_bind("XF86AudioNext", "playerctl next", "Next Track", { locked = true })
exec_bind("XF86AudioPrev", "playerctl previous", "Previous Track", { locked = true })
