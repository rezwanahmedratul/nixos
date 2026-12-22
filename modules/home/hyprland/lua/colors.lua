-- Load Runtime Layer Material You colors with safe fallback when unseeded.
local cfg = NIXOS_HYPR or {}
local env_state_home = os.getenv("XDG_STATE_HOME")
local colors_path
if env_state_home and env_state_home ~= "" then
  colors_path = env_state_home .. "/nixos/generated/hyprland-colors.lua"
elseif cfg.hyprColorsFile and cfg.hyprColorsFile ~= "" then
  colors_path = cfg.hyprColorsFile
else
  colors_path = (os.getenv("HOME") or "") .. "/.local/state/nixos/generated/hyprland-colors.lua"
end

local fallback = {
  mode = "dark",
  primary = "a8c7fa",
  secondary = "bec6dc",
  tertiary = "ddbce0",
  surface = "111318",
  surface_container = "1d2024",
  outline = "8e9099",
  outline_variant = "44474e",
  error = "ffb4ab",
  active_border = {
    "rgba(a8c7faff)",
    "rgba(ddbce0ff)",
  },
  inactive_border = "rgba(44474eff)",
  shadow_color = "rgba(000000ee)",
}

local ok, loaded = pcall(dofile, colors_path)
if not ok or type(loaded) ~= "table" then
  return fallback
end

local active_border = (type(loaded.active_border) == "table" and #loaded.active_border > 0)
    and loaded.active_border
  or fallback.active_border

local inactive_border = (type(loaded.inactive_border) == "string" and loaded.inactive_border ~= "")
    and loaded.inactive_border
  or fallback.inactive_border

local shadow_color = (type(loaded.shadow_color) == "string" and loaded.shadow_color ~= "")
    and loaded.shadow_color
  or fallback.shadow_color

return {
  mode = loaded.mode or fallback.mode,
  primary = loaded.primary or fallback.primary,
  secondary = loaded.secondary or fallback.secondary,
  tertiary = loaded.tertiary or fallback.tertiary,
  surface = loaded.surface or fallback.surface,
  surface_container = loaded.surface_container or fallback.surface_container,
  outline = loaded.outline or fallback.outline,
  outline_variant = loaded.outline_variant or fallback.outline_variant,
  error = loaded.error or fallback.error,
  active_border = active_border,
  inactive_border = inactive_border,
  shadow_color = shadow_color,
}
