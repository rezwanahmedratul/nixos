-- Quick Mirror / Extend presentation toggle (strictly declarative — ADR-0017).
--
-- Keeps declarative monitor rules from `NIXOS_HYPR.monitors` (variables.nix)
-- as the single source of truth. Mirroring applies `mirror = <primary>` onto
-- external outputs without rescaling the laptop panel; returning to Extend or
-- disconnecting the projector clears `mirror = ""` and re-applies declarative
-- monitor rules so the laptop display is never left oddly scaled.

local cfg = NIXOS_HYPR or {}

local M = {}

local mirrored = false
local mirrored_outputs = {}
local last_primary = nil
local pending_resets = {}

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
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

local function declarative_rules()
  local rules = {}
  for _, entry in ipairs(cfg.monitors or { ", preferred, auto, 1" }) do
    local spec = parse_monitor(entry)
    if spec then
      rules[#rules + 1] = spec
    end
  end
  return rules
end

local function rule_for_output(name, rules)
  local wildcard = nil
  for _, spec in ipairs(rules) do
    if spec.output == name then
      return spec
    elseif spec.output == "" and not wildcard then
      wildcard = spec
    end
  end
  return wildcard
end

local function is_internal(monitor)
  local name = monitor and monitor.name or ""
  return name:match("^eDP") ~= nil or name:match("^LVDS") ~= nil or name:match("^DSI") ~= nil
end

local function split_monitors(monitors)
  local sorted = {}
  for _, monitor in ipairs(monitors or {}) do
    sorted[#sorted + 1] = monitor
  end
  table.sort(sorted, function(left, right)
    local left_int = is_internal(left)
    local right_int = is_internal(right)
    if left_int ~= right_int then
      return left_int
    end
    local left_id = left.id or 0
    local right_id = right.id or 0
    if left_id ~= right_id then
      return left_id < right_id
    end
    return (left.name or "") < (right.name or "")
  end)

  if #sorted == 0 then
    return nil, {}
  end

  local primary = sorted[1]
  local externals = {}
  for i = 2, #sorted do
    externals[#externals + 1] = sorted[i]
  end
  return primary, externals
end

local function any_live_mirror(monitors)
  for _, monitor in ipairs(monitors or {}) do
    if monitor.is_mirror then
      return true
    end
  end
  return false
end

local function apply_extend(monitors, extra_clear)
  local rules = declarative_rules()
  local applied = {}

  local function restore_output(name)
    if not name or name == "" or applied[name] then
      return
    end
    applied[name] = true
    local rule = rule_for_output(name, rules)
    if rule then
      hl.monitor({
        output = name,
        mode = rule.mode,
        position = rule.position,
        scale = rule.scale,
        mirror = "",
      })
    else
      hl.monitor({
        output = name,
        mode = "preferred",
        position = "auto",
        scale = "auto",
        mirror = "",
      })
    end
  end

  for _, monitor in ipairs(monitors or {}) do
    restore_output(monitor.name)
  end
  for _, name in ipairs(extra_clear or {}) do
    restore_output(name)
  end
end

local function show_osd(mode)
  if hl and hl.dispatch and hl.dsp and hl.dsp.exec_cmd then
    local cmd = "qs ipc call osd showDisplay " .. shell_quote(mode) .. " >/dev/null 2>&1 || true"
    hl.dispatch(hl.dsp.exec_cmd(cmd))
  end
end

local function reconcile_workspaces(gone)
  local ok, ws = pcall(require, "nixos.monitor-workspaces")
  if ok and ws and ws.reconcile then
    ws.reconcile(nil, gone)
  end
end

function M.is_mirrored()
  return mirrored
end

function M.toggle()
  if not (hl and hl.get_monitors and hl.monitor) then
    show_osd("single")
    return "single"
  end

  local monitors = hl.get_monitors() or {}
  local primary, externals = split_monitors(monitors)
  if not primary or #externals == 0 then
    if mirrored or any_live_mirror(monitors) then
      local extra = mirrored_outputs
      mirrored = false
      mirrored_outputs = {}
      last_primary = nil
      apply_extend(monitors, extra)
    end
    show_osd("single")
    return "single"
  end

  if mirrored or any_live_mirror(monitors) then
    local extra = mirrored_outputs
    mirrored = false
    mirrored_outputs = {}
    last_primary = nil
    apply_extend(monitors, extra)
    reconcile_workspaces()
    show_osd("extended")
    return "extended"
  end

  local targets = {}
  for _, external in ipairs(externals) do
    hl.monitor({
      output = external.name,
      mode = "preferred",
      position = "auto",
      scale = 1,
      mirror = primary.name,
    })
    targets[#targets + 1] = external.name
  end

  mirrored = true
  mirrored_outputs = targets
  last_primary = primary.name
  show_osd("mirrored")
  return "mirrored"
end

function M.reset_if_disconnected(gone)
  if not (hl and hl.get_monitors and hl.monitor) then
    return false
  end

  local all_monitors = hl.get_monitors() or {}
  local was_mirrored = mirrored or any_live_mirror(all_monitors)
  if not was_mirrored then
    return false
  end

  local remaining = {}
  for _, monitor in ipairs(all_monitors) do
    if monitor.name ~= gone then
      remaining[#remaining + 1] = monitor
    end
  end

  local _, externals = split_monitors(remaining)
  local lost_primary = (last_primary ~= nil and gone == last_primary)
  if #externals > 0 and not lost_primary then
    return false
  end

  local extra = {}
  for _, name in ipairs(mirrored_outputs) do
    extra[#extra + 1] = name
  end
  if gone and gone ~= "" then
    extra[#extra + 1] = gone
  end

  mirrored = false
  mirrored_outputs = {}
  last_primary = nil
  apply_extend(remaining, extra)
  reconcile_workspaces(gone)
  show_osd("extended")
  return true
end

if hl and hl.on and not _G.NIXOS_HYPR_RELOADING then
  hl.on("monitor.removed", function(monitor)
    local name = monitor and monitor.name
    if not name then
      return
    end

    local function handle_removal()
      if pending_resets[name] ~= handle_removal then
        return
      end
      pending_resets[name] = nil
      M.reset_if_disconnected(name)
    end

    pending_resets[name] = handle_removal
    if hl.timer then
      hl.timer(handle_removal, { type = "oneshot", timeout = 1 })
    else
      handle_removal()
    end
  end)
end

return M
