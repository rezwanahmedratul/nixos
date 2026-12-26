local cfg = NIXOS_HYPR or {}
local colors = require("nixos.colors")

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function parse_monitor(entry)
  local line = trim(entry)
  if line == "" or line:sub(1, 1) == "#" then
    return nil
  end
  line = line:gsub("^monitor%s*=%s*", "")
  local output, mode, position, scale = line:match("^([^,]*),([^,]+),([^,]+),(.+)$")
  if not mode then
    return nil
  end
  return {
    output = trim(output),
    mode = trim(mode),
    position = trim(position),
    scale = trim(scale),
  }
end

for _, entry in ipairs(cfg.monitors or { ", preferred, auto, 1" }) do
  local spec = parse_monitor(entry)
  if spec then
    hl.monitor(spec)
  end
end

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

if cfg.softwareRender then
  hl.env("WLR_RENDERER_ALLOW_SOFTWARE", "1")
  hl.env("LIBGL_ALWAYS_SOFTWARE", "1")
end

-- Strictly declarative Hyprland settings from NIXOS_HYPR
local visual_defaults = cfg.visualDefaults or {}

local force_sw_fallback = cfg.autoSoftwareFallback ~= false and cfg.softwareRender == true
local blur_enabled = (cfg.blurEnable ~= false) and not force_sw_fallback
local shadow_enabled = (cfg.shadowEnable ~= false) and not force_sw_fallback
local animations_enabled = (cfg.animationsEnable ~= false) and not force_sw_fallback

hl.config({
  general = {
    layout = "dwindle",
    gaps_in = visual_defaults.gaps_in or 1,
    gaps_out = visual_defaults.gaps_out or 0,
    border_size = visual_defaults.border_size or 0,
    resize_on_border = true,
    allow_tearing = false,
    col = {
      active_border = {
        colors = colors.active_border,
        angle = 45,
      },
      inactive_border = colors.inactive_border,
    },
  },

  dwindle = {
    preserve_split = true,
    smart_resizing = true,
    use_active_for_splits = true,
  },

  decoration = {
    rounding = visual_defaults.rounding or 12,
    rounding_power = 2.5,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    blur = {
      enabled = blur_enabled,
      size = 10,
      passes = 3,
      xray = true,
      contrast = 0.89,
      vibrancy = 0.5,
      noise = 0.05,
      special = true,
      ignore_opacity = false,
      new_optimizations = true,
    },
    shadow = {
      enabled = shadow_enabled,
      range = 12,
      render_power = 3,
      color = colors.shadow_color,
    },
  },

  animations = {
    enabled = animations_enabled,
  },

  misc = {
    disable_autoreload = true,
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    mouse_move_enables_dpms = true,
    key_press_enables_dpms = true,
    allow_session_lock_restore = true,
    enable_anr_dialog = true,
    anr_missed_pings = 15,
    initial_workspace_tracking = 0,
    vrr = cfg.isVm and 0 or 2,
  },

  layers = {
    layers_hog_keyboard_focus = true,
  },

  ecosystem = {
    no_donation_nag = true,
    no_update_news = true,
  },

  xwayland = {
    force_zero_scaling = true,
  },

  input = {
    kb_layout = cfg.keyboardLayout or "us",
    kb_variant = cfg.keyboardVariant or "",
    kb_options = "",
    numlock_by_default = false,
    repeat_delay = 300,
    repeat_rate = 50,
    follow_mouse = 1,
  },
})

if cfg.touchpadEnable then
  hl.config({
    input = {
      touchpad = {
        natural_scroll = true,
        tap_to_click = true,
        disable_while_typing = true,
      },
    },
  })

  if not _G.NIXOS_HYPR_RELOADING then
    hl.gesture({
      fingers = 3,
      direction = "horizontal",
      action = "workspace",
    })

    hl.gesture({
      fingers = 3,
      direction = "pinch",
      action = "fullscreen",
    })

    hl.gesture({
      fingers = 4,
      direction = "up",
      action = function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call overview toggle"))
      end,
    })

    hl.gesture({
      fingers = 4,
      direction = "down",
      action = function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call overview toggle"))
      end,
    })
  end
end

if cfg.isVm then
  -- VirtIO-GPU exposes only XRGB8888 for KMS scanout; keeping non-KMS dmabuf
  -- formats enabled lets EGL clients allocate alpha configs cleanly.
  hl.config({
    quirks = {
      skip_non_kms_dmabuf_formats = false,
    },
    cursor = {
      no_hardware_cursors = cfg.noHardwareCursors ~= nil and cfg.noHardwareCursors or 1,
      enable_hyprcursor = false,
      hide_on_key_press = true,
    },
    render = {
      direct_scanout = 0,
    },
  })
else
  local cursor_cfg = {
    hide_on_key_press = true,
    sync_gsettings_theme = true,
  }
  if cfg.noHardwareCursors ~= nil then
    cursor_cfg.no_hardware_cursors = cfg.noHardwareCursors
  end
  hl.config({
    cursor = cursor_cfg,
  })
end
