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

-- Non-Latin keyboard layout guard: Hyprland resolves keybindings against the
-- first entry in kb_layout, so Latin-keysym bindings only fire when a Latin
-- layout leads. Auto-prepend `us` (preserving variant pairing) and enable
-- Left Alt + Right Alt switching when the primary layout is non-Latin.
local non_latin_layouts =
  " af am ara bd bg by et ge gr il in iq ir kg kh kz la lk mk mm mn mv np rs ru sy th tj ua "
local non_latin_us_variants = " chr rus "

local function is_non_latin(layout, variant)
  local v = variant or ""
  if layout == "rs" and v:match("^latin") and not v:match("^latinunicode") then
    return false
  end
  return non_latin_layouts:find(" " .. (layout or "") .. " ", 1, true) ~= nil
end

local kb_layout = cfg.keyboardLayout or "us"
local kb_variant = cfg.keyboardVariant or ""
local kb_options = ""

if is_non_latin(kb_layout:match("^[^,]*"), kb_variant:match("^[^,]*")) then
  local layouts, variants = {}, {}
  for layout in (kb_layout .. ","):gmatch("([^,]*),") do
    layouts[#layouts + 1] = layout
  end
  for variant in (kb_variant .. ","):gmatch("([^,]*),") do
    variants[#variants + 1] = variant
  end
  while #variants < #layouts do
    variants[#variants + 1] = ""
  end

  local us_variant = ""
  for i, layout in ipairs(layouts) do
    if layout == "us" and not non_latin_us_variants:find(" " .. (variants[i] or "") .. " ", 1, true) then
      us_variant = variants[i] or ""
      table.remove(layouts, i)
      table.remove(variants, i)
      break
    end
  end

  table.insert(layouts, 1, "us")
  table.insert(variants, 1, us_variant)
  kb_layout = table.concat(layouts, ",")
  kb_variant = table.concat(variants, ",")
  kb_options = "grp:alts_toggle"
end

if kb_options == "" then
  local layouts = {}
  for layout in (kb_layout .. ","):gmatch("([^,]*),") do
    layouts[#layouts + 1] = layout
  end
  if #layouts > 1 then
    for _, layout in ipairs(layouts) do
      if non_latin_layouts:find(" " .. layout .. " ", 1, true) then
        kb_options = "grp:alts_toggle"
        break
      end
    end
  end
end

local bell_sound = (hl.get_config and hl.get_config("misc.bell_sound") ~= nil) and "none" or nil

hl.config({
  general = {
    layout = "dwindle",
    gaps_in = visual_defaults.gaps_in or 1,
    gaps_out = visual_defaults.gaps_out or 0,
    border_size = visual_defaults.border_size or 0,
    resize_on_border = true,
    extend_border_grab_area = 8,
    hover_icon_on_border = true,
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

  scrolling = {
    column_width = 0.49,
  },

  binds = {
    hide_special_on_workspace_change = true,
  },

  cursor = {
    hide_on_key_press = true,
    sync_gsettings_theme = false,
  },

  render = {
    -- Keep HDR displays in SDR when a window goes fullscreen to avoid washed-out SDR content.
    cm_auto_hdr = 0,
  },

  decoration = {
    rounding = visual_defaults.rounding or 12,
    rounding_power = 2.5,
    active_opacity = 1.0,
    inactive_opacity = 1.0,
    dim_inactive = true,
    dim_strength = 0.07,
    dim_special = 0.35,
    blur = {
      enabled = blur_enabled,
      size = 10,
      passes = 3,
      xray = false,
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
    anr_missed_pings = 3,
    on_focus_under_fullscreen = 1,
    initial_workspace_tracking = 0,
    -- Keep VRR off to prevent Intel/AMD fullscreen blanking/flicker.
    vrr = 0,
    bell_sound = bell_sound,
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
    kb_layout = kb_layout,
    kb_variant = kb_variant,
    kb_options = kb_options,
    numlock_by_default = false,
    repeat_delay = 300,
    repeat_rate = 50,
    follow_mouse = 1,
    sensitivity = 0.0,
    scroll_factor = 1.0,
  },
})

if cfg.touchpadEnable then
  hl.config({
    input = {
      touchpad = {
        natural_scroll = true,
        tap_to_click = true,
        disable_while_typing = true,
        clickfinger_behavior = true,
        scroll_factor = 1.1,
      },
    },
  })

  hl.device({
    name = "elan07ac:00-04f3:31ec-touchpad",
    sensitivity = 0.3,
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
    },
    render = {
      direct_scanout = 0,
    },
  })
elseif cfg.noHardwareCursors ~= nil then
  hl.config({
    cursor = {
      no_hardware_cursors = cfg.noHardwareCursors,
    },
  })
end
