local cfg = NIXOS_HYPR or {}
local ok_ws, workspaces = pcall(require, "nixos.monitor-workspaces")
if not ok_ws or type(workspaces) ~= "table" then
  workspaces = {
    focus = function(slot)
      return hl.dsp.focus({ workspace = slot })
    end,
    move_window = function(slot)
      return hl.dsp.window.move({ workspace = slot })
    end,
    move_to_monitor = function() end,
    move_window_to_monitor = function() end,
  }
end
local ok_dm, display_mode = pcall(require, "nixos.display-mode")
if not ok_dm or type(display_mode) ~= "table" then
  display_mode = {
    toggle = function() end,
  }
end
local mod = "SUPER"
local terminal = cfg.terminal or "alacritty"

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local brightness_display_bin = cfg.brightnessDisplayBin and shell_quote(cfg.brightnessDisplayBin) or "nixos-brightness-display"
local kbd_backlight_bin = cfg.kbdBacklightBin and shell_quote(cfg.kbdBacklightBin) or "nixos-kbd-backlight"
local touchpad_toggle_bin = cfg.touchpadToggleBin and shell_quote(cfg.touchpadToggleBin) or "nixos-touchpad-toggle"
local power_profile_cycle_bin = cfg.powerProfileCycleBin and shell_quote(cfg.powerProfileCycleBin) or "nixos-power-profile-cycle"
local audio_output_switch_bin = cfg.audioOutputSwitchBin and shell_quote(cfg.audioOutputSwitchBin) or "nixos-audio-output-switch"
local lid_event_bin = cfg.lidEventBin and shell_quote(cfg.lidEventBin) or "nixos-lid-event"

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
exec_bind(mod .. " + SHIFT + O", shell_ipc("capture", "qr"), "Scan QR Code (Sensitive)")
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

-- Power / Session actions (route destructive actions through confirmation screen)
exec_bind(mod .. " + ALT + 0", "nixos-reload-shell", "Reload Desktop Shell & Hyprland")
exec_bind(mod .. " + ALT + P", shell_ipc("session", "toggleAction poweroff"), "Session / Power Screen (Power Off)")
exec_bind(mod .. " + ALT + R", shell_ipc("session", "toggleAction reboot"), "Session / Power Screen (Reboot)")
-- Not locked: a locked session hides the menu until unlock, and the key
-- doubles as the fingerprint reader on Macs and some laptops, so a press
-- to wake the lock and unlock with a finger left the menu open behind it.
exec_bind("XF86PowerOff", shell_ipc("session", "toggle"), "Session / Power Screen")

-- Screen zoom (cursor.zoom_factor, clamped to 1x..4x)
hl.bind(mod .. " + CTRL + Z", function()
  local zoom = (hl.get_config and hl.get_config("cursor.zoom_factor")) or 1
  hl.config({ cursor = { zoom_factor = math.min(zoom + 1, 4) } })
end, { description = "Zoom In" })

hl.bind(mod .. " + CTRL + SHIFT + Z", function()
  local zoom = (hl.get_config and hl.get_config("cursor.zoom_factor")) or 1
  hl.config({ cursor = { zoom_factor = math.max(zoom - 1, 1) } })
end, { description = "Zoom Out" })

hl.bind(mod .. " + CTRL + ALT + Z", function()
  hl.config({ cursor = { zoom_factor = 1 } })
end, { description = "Reset Zoom" })

-- Window gaps toggle
local gaps_disabled = false
hl.bind(mod .. " + SHIFT + BACKSPACE", function()
  gaps_disabled = not gaps_disabled
  local visual = cfg.visualDefaults or {}
  if gaps_disabled then
    hl.config({
      general = { gaps_in = 0, gaps_out = 0, border_size = 0 },
      decoration = { rounding = 0 },
    })
  else
    hl.config({
      general = {
        gaps_in = visual.gaps_in or 4,
        gaps_out = visual.gaps_out or 4,
        border_size = visual.border_size or 0,
      },
      decoration = { rounding = visual.rounding or 12 },
    })
  end
end, { description = "Toggle Window Gaps" })

-- Per-workspace layout cycling (dwindle / floating / scrolling)
local layout_order = { "dwindle", "floating", "scrolling" }
local workspace_layouts = {}
local FLOATED_TAG = "nixos-mode-floated"

local function cycle_workspace_layout()
  if not (hl.get_active_workspace and hl.get_workspace_windows) then
    return
  end
  local ws = hl.get_active_workspace()
  local id = ws and tonumber(ws.id)
  if not id or id < 1 then
    return
  end
  local key = tostring(id)
  local current = workspace_layouts[key] or (ws.tiledLayout and ws.tiledLayout ~= "" and ws.tiledLayout) or "dwindle"
  local next_idx = 1
  for i, mode in ipairs(layout_order) do
    if mode == current then
      next_idx = (i % #layout_order) + 1
      break
    end
  end
  local next_mode = layout_order[next_idx]
  local windows = hl.get_workspace_windows(key) or {}

  if current == "floating" and next_mode ~= "floating" then
    for _, win in ipairs(windows) do
      local claimed = false
      for _, tag in ipairs(win.tags or {}) do
        if tag == FLOATED_TAG or tag == FLOATED_TAG .. "*" then
          claimed = true
          break
        end
      end
      if claimed and not win.pinned then
        hl.dispatch(hl.dsp.window.tag({ tag = "-" .. FLOATED_TAG, window = win }))
        hl.dispatch(hl.dsp.window.float({ action = "off", window = win }))
      end
    end
  end

  if next_mode == "floating" then
    for _, win in ipairs(windows) do
      if not win.floating and (win.fullscreen or 0) == 0 then
        hl.dispatch(hl.dsp.window.tag({ tag = "+" .. FLOATED_TAG, window = win }))
        hl.dispatch(hl.dsp.window.float({ action = "on", window = win }))
      end
    end
  elseif hl.workspace_rule then
    hl.workspace_rule({ workspace = key, layout = next_mode })
  end

  workspace_layouts[key] = next_mode
end

hl.bind(mod .. " + BACKSLASH", cycle_workspace_layout, { description = "Cycle Workspace Layout" })

-- Window management & layout (dwindle + groups)
hl.bind(mod .. " + X", hl.dsp.window.close(), { description = "Close Active Window" })
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "fullscreen" }), { description = "Fullscreen" })
hl.bind(mod .. " + Z", hl.dsp.window.fullscreen({ mode = "maximized" }), { description = "Maximize (Keep Bar)" })
hl.bind(mod .. " + CTRL + F", hl.dsp.window.float({ action = "toggle" }), { description = "Toggle Floating" })
hl.bind(mod .. " + CTRL + P", hl.dsp.window.pin({ action = "toggle" }), { description = "Pin Window" })
hl.bind(mod .. " + CTRL + C", hl.dsp.window.center(), { description = "Center Window" })
hl.bind(mod .. " + U", hl.dsp.exec_raw("focusurgentorlast"), { description = "Focus Urgent or Last Window" })
hl.bind(mod .. " + ALT + F", hl.dsp.exec_raw("workspaceopt allfloat"), { description = "Float All Windows" })
hl.bind(mod .. " + P", hl.dsp.window.pseudo({ action = "toggle" }), { description = "Pseudo Tile" })
hl.bind(mod .. " + SHIFT + I", hl.dsp.layout("togglesplit"), { description = "Toggle Split" })
hl.bind(mod .. " + ALT + G", hl.dsp.group.toggle(), { description = "Toggle Window Group" })
hl.bind(mod .. " + BRACKETRIGHT", hl.dsp.group.next(), { description = "Next Group Tab" })
hl.bind(mod .. " + BRACKETLEFT", hl.dsp.group.prev(), { description = "Previous Group Tab" })
hl.bind(mod .. " + ALT + BRACKETRIGHT", hl.dsp.group.move_window({ direction = "right" }), { description = "Move Into Group Right" })
hl.bind(mod .. " + ALT + BRACKETLEFT", hl.dsp.group.move_window({ direction = "left" }), { description = "Move Into Group Left" })
exec_bind(mod .. " + SHIFT + C", shell_ipc("session", "toggleAction logout"), "Session / Power Screen (Exit)")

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

-- Interactive resize submap (SUPER + R, HJKL/Arrows ±40px, Shift fine ±10px, Esc/Return to exit)
if hl.define_submap then
  hl.bind(mod .. " + R", hl.dsp.submap("resize"), { description = "Resize Submap" })
  hl.define_submap("resize", function()
    for _, d in ipairs(dirs) do
      local dx = d.dir == "left" and -40 or (d.dir == "right" and 40 or 0)
      local dy = d.dir == "up" and -40 or (d.dir == "down" and 40 or 0)
      local fx = d.dir == "left" and -10 or (d.dir == "right" and 10 or 0)
      local fy = d.dir == "up" and -10 or (d.dir == "down" and 10 or 0)
      hl.bind(d.key, hl.dsp.window.resize({ x = dx, y = dy, relative = true }), { description = "Resize " .. d.dir, repeating = true })
      hl.bind(d.arrow, hl.dsp.window.resize({ x = dx, y = dy, relative = true }), { description = "Resize " .. d.dir, repeating = true })
      hl.bind("SHIFT + " .. d.key, hl.dsp.window.resize({ x = fx, y = fy, relative = true }), { description = "Resize Fine " .. d.dir, repeating = true })
      hl.bind("SHIFT + " .. d.arrow, hl.dsp.window.resize({ x = fx, y = fy, relative = true }), { description = "Resize Fine " .. d.dir, repeating = true })
    end
    hl.bind("ESCAPE", hl.dsp.submap("reset"), { description = "Exit Resize Submap" })
    hl.bind("RETURN", hl.dsp.submap("reset"), { description = "Exit Resize Submap" })
  end)
end

-- Move active workspace or window across monitors
hl.bind(mod .. " + CTRL + ALT + H", workspaces.move_to_monitor("l"), { description = "Move Workspace to Monitor Left" })
hl.bind(mod .. " + CTRL + ALT + LEFT", workspaces.move_to_monitor("l"), { description = "Move Workspace to Monitor Left" })
hl.bind(mod .. " + CTRL + ALT + L", workspaces.move_to_monitor("r"), { description = "Move Workspace to Monitor Right" })
hl.bind(mod .. " + CTRL + ALT + RIGHT", workspaces.move_to_monitor("r"), { description = "Move Workspace to Monitor Right" })
hl.bind(mod .. " + CTRL + SHIFT + H", workspaces.move_window_to_monitor("l"), { description = "Move Window to Monitor Left" })
hl.bind(mod .. " + CTRL + SHIFT + LEFT", workspaces.move_window_to_monitor("l"), { description = "Move Window to Monitor Left" })
hl.bind(mod .. " + CTRL + SHIFT + L", workspaces.move_window_to_monitor("r"), { description = "Move Window to Monitor Right" })
hl.bind(mod .. " + CTRL + SHIFT + RIGHT", workspaces.move_window_to_monitor("r"), { description = "Move Window to Monitor Right" })

-- Per-monitor workspaces (slots 1..10 inside focused monitor's EDID block)
for i = 1, 10 do
  local key = tostring(i % 10)
  hl.bind(mod .. " + " .. key, workspaces.focus(i), { description = "Workspace " .. i })
  hl.bind(mod .. " + SHIFT + " .. key, workspaces.move_window(i), { description = "Move to Workspace " .. i })
end

-- Quick Mirror / Extend presentation toggle (leaves SUPER + P as Pseudo Tile)
hl.bind("XF86Display", display_mode.toggle, { description = "Toggle Mirror / Extend Display" })
hl.bind(mod .. " + SHIFT + P", display_mode.toggle, { description = "Toggle Mirror / Extend Display" })

-- Special workspace & named scratchpad
hl.bind(mod .. " + SPACE", hl.dsp.workspace.toggle_special(), { description = "Toggle Special Workspace" })
hl.bind(mod .. " + SHIFT + SPACE", hl.dsp.window.move({ workspace = "special" }), { description = "Move to Special Workspace" })
hl.bind(mod .. " + GRAVE", hl.dsp.workspace.toggle_special("scratchpad"), { description = "Toggle Scratchpad" })
hl.bind(mod .. " + SHIFT + GRAVE", hl.dsp.window.move({ workspace = "special:scratchpad" }), { description = "Move to Scratchpad" })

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

-- Going backwards lowers the window it leaves instead of raising the one it lands on:
-- bring_to_top moves the active window to the end of the same list cycle_next walks,
-- so a raise here ping-pongs.
hl.bind("ALT + SHIFT + TAB", function()
  hl.dispatch(hl.dsp.window.alter_zorder({ mode = "bottom" }))
  hl.dispatch(hl.dsp.window.cycle_next("prev"))
end, { description = "Cycle Windows Reverse" })

-- Mouse move / resize
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true, description = "Move Window" })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true, description = "Resize Window" })

-- Hardware media, brightness, keyboard backlight, touchpad, power profile, and CapsLock OSD keys
exec_bind("Caps_Lock", "sleep 0.05 && " .. shell_ipc("osd", "showCapsLock") .. " >/dev/null 2>&1 || true", "Caps Lock OSD", { locked = true, release = true, non_consuming = true })
exec_bind("XF86AudioRaiseVolume", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+ && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Up", { locked = true, repeating = true })
exec_bind("XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%- && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Down", { locked = true, repeating = true })
exec_bind("ALT + XF86AudioRaiseVolume", "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 1%+ && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Up Precise", { locked = true, repeating = true })
exec_bind("ALT + XF86AudioLowerVolume", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 1%- && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Volume Down Precise", { locked = true, repeating = true })
exec_bind("XF86MonBrightnessUp", brightness_display_bin .. " +5% >/dev/null 2>&1 || true", "Brightness Up", { locked = true, repeating = true })
exec_bind("XF86MonBrightnessDown", brightness_display_bin .. " 5%- >/dev/null 2>&1 || true", "Brightness Down", { locked = true, repeating = true })
exec_bind("ALT + XF86MonBrightnessUp", brightness_display_bin .. " +1% >/dev/null 2>&1 || true", "Brightness Up Precise", { locked = true, repeating = true })
exec_bind("ALT + XF86MonBrightnessDown", brightness_display_bin .. " 1%- >/dev/null 2>&1 || true", "Brightness Down Precise", { locked = true, repeating = true })
exec_bind("SHIFT + XF86MonBrightnessUp", brightness_display_bin .. " 100% >/dev/null 2>&1 || true", "Brightness Maximum", { locked = true })
exec_bind("SHIFT + XF86MonBrightnessDown", brightness_display_bin .. " 1% >/dev/null 2>&1 || true", "Brightness Minimum", { locked = true })

exec_bind("XF86KbdBrightnessUp", kbd_backlight_bin .. " up", "Keyboard Brightness Up", { locked = true, repeating = true })
exec_bind("XF86KbdBrightnessDown", kbd_backlight_bin .. " down", "Keyboard Brightness Down", { locked = true, repeating = true })
exec_bind("XF86KbdLightOnOff", kbd_backlight_bin .. " cycle", "Keyboard Backlight Cycle", { locked = true })
exec_bind("XF86TouchpadToggle", touchpad_toggle_bin .. " toggle", "Toggle Touchpad", { locked = true })
exec_bind("XF86TouchpadOn", touchpad_toggle_bin .. " on", "Enable Touchpad", { locked = true })
exec_bind("XF86TouchpadOff", touchpad_toggle_bin .. " off", "Disable Touchpad", { locked = true })
exec_bind("XF86PerformanceMode", power_profile_cycle_bin, "Cycle Power Profile", { locked = true })

exec_bind("XF86AudioMute", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle && " .. shell_ipc("osd", "showVolume") .. " >/dev/null 2>&1 || true", "Mute Toggle", { locked = true })
exec_bind("SHIFT + XF86AudioMute", audio_output_switch_bin, "Switch Audio Output", { locked = true })
exec_bind("XF86AudioMicMute", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", "Mic Mute Toggle", { locked = true })
exec_bind("XF86AudioPlay", "playerctl play-pause", "Play / Pause", { locked = true })
exec_bind("XF86AudioPause", "playerctl play-pause", "Play / Pause", { locked = true })
exec_bind("XF86AudioNext", "playerctl next", "Next Track", { locked = true })
exec_bind("XF86AudioPrev", "playerctl previous", "Previous Track", { locked = true })

-- Multi-platform lid switch bindings
local lid_switches = {
  "Lid Switch",
  "Apple SMC power/lid events",
  "cros_ec_buttons",
  "gpio-keys",
}

for _, switch_name in ipairs(lid_switches) do
  hl.bind("switch:on:" .. switch_name, hl.dsp.exec_cmd(lid_event_bin .. " close"), { locked = true })
  hl.bind("switch:off:" .. switch_name, hl.dsp.exec_cmd(lid_event_bin .. " open"), { locked = true })
end
