-- EDID-based per-monitor workspace blocks (10 slots per physical monitor).
--
-- Hyprland numbers workspaces globally, so each physical monitor owns a block
-- of 10: the internal laptop panel claims 1-10 (block 0), the next monitor
-- gets 11-20 (block 1), and so on. SUPER + 3 focuses slot 3 in the focused
-- monitor's block.
--
-- Blocks are keyed by EDID description (make/model/serial) rather than fragile
-- connector names or transient Hyprland monitor IDs, so dock/HDMI/USB-C
-- reconnects keep the same workspace block. Ephemeral state lives under
-- $XDG_STATE_HOME/nixos/monitors/ while declarative `monitors` stay in
-- hosts/<host>/variables.nix.
--
-- Unplugged monitors' workspaces merge onto active monitors (recording origin
-- in workspaces-merged) and restore cleanly to their original numbers when the
-- monitor returns.

local cfg = NIXOS_HYPR or {}

local SLOTS = 10

local function resolve_state_dir()
  if cfg.monitorStateDir and cfg.monitorStateDir ~= "" then
    return cfg.monitorStateDir
  end
  local state_home = os.getenv("XDG_STATE_HOME")
  if not state_home or state_home == "" then
    state_home = (os.getenv("HOME") or "") .. "/.local/state"
  end
  return state_home .. "/nixos/monitors"
end

local STATE_DIR = resolve_state_dir()
local STATE_FILE = STATE_DIR .. "/workspaces"
local MERGED_FILE = STATE_DIR .. "/workspaces-merged"
local EPHEMERAL_FILE = STATE_DIR .. "/workspaces-ephemeral"

local M = { slots = SLOTS }

-- Identity -> block index (0-based), kept across reconnects and sessions.
local blocks = {}
local written = nil
local state_dir_ready = false

-- Identities of outputs created dynamically by the compositor (e.g. headless).
-- Cleared across sessions when no longer attached.
local ephemeral = {}
local written_ephemeral = nil

-- Connector -> identity for monitors currently connected.
local current = {}

-- Workspace id -> { id = original_id, identity = origin_identity }
local merged = {}

-- Connector -> latest deferred removal callback.
local pending_removals = {}

local function shell_quote(value)
  return "'" .. tostring(value):gsub("'", "'\\''") .. "'"
end

local function block_of_id(id)
  return math.floor((id - 1) / SLOTS)
end

local function open_state_file(path)
  local file = io.open(path, "w")
  if file then
    state_dir_ready = true
    return file
  end

  if state_dir_ready then
    return nil
  end

  state_dir_ready = true
  os.execute("mkdir -p " .. shell_quote(STATE_DIR))
  return io.open(path, "w")
end

local function load_blocks()
  local file = io.open(STATE_FILE, "r")
  if not file then
    return
  end
  state_dir_ready = true

  for line in file:lines() do
    local block, connector, identity = line:match("^(%d+)\t([^\t]*)\t(.+)$")
    if block then
      blocks[identity] = tonumber(block)
      if connector ~= "" then
        current[connector] = identity
      end
    end
  end

  file:close()
end

local function load_ephemeral()
  local file = io.open(EPHEMERAL_FILE, "r")
  if not file then
    written_ephemeral = ""
    return
  end
  state_dir_ready = true

  for line in file:lines() do
    if line ~= "" then
      ephemeral[line] = true
    end
  end

  file:close()
end

local function save_ephemeral()
  local ids = {}
  for identity in pairs(ephemeral) do
    ids[#ids + 1] = identity .. "\n"
  end
  table.sort(ids)

  local content = table.concat(ids)
  if content == written_ephemeral then
    return
  end

  local file = open_state_file(EPHEMERAL_FILE)
  if file then
    file:write(content)
    file:close()
    written_ephemeral = content
  end
end

local function load_merged()
  local file = io.open(MERGED_FILE, "r")
  if not file then
    return
  end
  state_dir_ready = true

  for line in file:lines() do
    local id, original, identity = line:match("^(%d+)\t(%d+)\t(.+)$")
    if id then
      merged[tonumber(id)] = { id = tonumber(original), identity = identity }
    end
  end

  file:close()
end

local function save_merged()
  local ids = {}
  for id in pairs(merged) do
    ids[#ids + 1] = id
  end
  table.sort(ids)

  local lines = {}
  for _, id in ipairs(ids) do
    lines[#lines + 1] = id .. "\t" .. merged[id].id .. "\t" .. merged[id].identity .. "\n"
  end

  local file = open_state_file(MERGED_FILE)
  if file then
    file:write(table.concat(lines))
    file:close()
  end
end

local function save(monitors, identities)
  local connector = {}
  for _, monitor in ipairs(monitors) do
    connector[identities[monitor.name]] = monitor.name
  end

  local rows = {}
  for identity, block in pairs(blocks) do
    rows[#rows + 1] = {
      block = block,
      line = block .. "\t" .. (connector[identity] or "") .. "\t" .. identity,
    }
  end
  table.sort(rows, function(left, right)
    if left.block ~= right.block then
      return left.block < right.block
    end
    return left.line < right.line
  end)

  local lines = {}
  for _, row in ipairs(rows) do
    lines[#lines + 1] = row.line
  end
  local content = table.concat(lines, "\n") .. "\n"

  if content ~= written then
    local file = open_state_file(STATE_FILE)
    if file then
      file:write(content)
      file:close()
      written = content
    end
  end

  save_ephemeral()
end

load_blocks()
load_ephemeral()
load_merged()

local function is_internal(monitor)
  local name = monitor and monitor.name or ""
  return name:match("^eDP") ~= nil or name:match("^LVDS") ~= nil or name:match("^DSI") ~= nil
end

local function connected(gone)
  if not (hl and hl.get_monitors) then
    return {}
  end

  local monitors = {}
  for _, monitor in ipairs(hl.get_monitors() or {}) do
    if not monitor.is_mirror and monitor.name ~= gone then
      monitors[#monitors + 1] = monitor
    end
  end

  -- Laptop internal panel claims the first block (1-10) regardless of attach order.
  table.sort(monitors, function(left, right)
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

  return monitors
end

local function described(monitor)
  local description = monitor and monitor.description or ""
  return description ~= "" and description or (monitor and monitor.name or "")
end

-- Two identical monitors without serials are disambiguated with " #2", " #3", ...
-- while preserving each connected port's identity so unplugging one does not
-- hand its block to the sibling.
local function identities_of(monitors)
  local identities = {}
  local taken = {}

  for _, monitor in ipairs(monitors) do
    local identity = current[monitor.name]
    if identity and not taken[identity] and identity:gsub(" #%d+$", "") == described(monitor) then
      identities[monitor.name] = identity
      taken[identity] = true
    end
  end

  local ordered = {}
  for _, monitor in ipairs(monitors) do
    ordered[#ordered + 1] = monitor
  end
  table.sort(ordered, function(left, right)
    return (left.name or "") < (right.name or "")
  end)

  for _, monitor in ipairs(ordered) do
    if not identities[monitor.name] then
      local base = described(monitor)
      local identity = base
      local count = 1
      while taken[identity] do
        count = count + 1
        identity = base .. " #" .. count
      end
      identities[monitor.name] = identity
      taken[identity] = true
    end
  end

  current = identities
  return identities
end

function M.identities()
  return identities_of(connected())
end

local function free_block()
  local taken = {}
  for _, block in pairs(blocks) do
    taken[block] = true
  end

  local block = 0
  while taken[block] do
    block = block + 1
  end
  return block
end

local function ephemeral_output(monitor)
  local hardware = monitor.hardware_details
  if hardware ~= nil then
    return hardware.backend == "headless"
  end
  return (monitor.description or "") == ""
    and (monitor.physical_width or 0) == 0
    and (monitor.physical_height or 0) == 0
end

local function prune_ephemeral(present)
  local dropped = false
  for identity in pairs(ephemeral) do
    if not present[identity] then
      ephemeral[identity] = nil
      blocks[identity] = nil
      dropped = true
    end
  end
  return dropped
end

local function assign(monitors)
  local identities = identities_of(monitors)
  local by_connector = {}

  for _, monitor in ipairs(monitors) do
    local identity = identities[monitor.name]
    ephemeral[identity] = ephemeral_output(monitor) or nil
    if not blocks[identity] then
      blocks[identity] = free_block()
    end
    by_connector[monitor.name] = blocks[identity]
  end

  save(monitors, identities)
  return by_connector, identities
end

local function identity_of_block(block)
  for identity, owned in pairs(blocks) do
    if owned == block then
      return identity
    end
  end
  return nil
end

local function carry_merged(old, id)
  if merged[old] or merged[id] then
    merged[id] = merged[old]
    merged[old] = nil
    save_merged()
  end
end

local function renumber(workspace, id)
  local old = workspace.id
  hl.dispatch(hl.dsp.workspace.change_id({ workspace = tostring(old), id = id }))
  carry_merged(old, id)
end

local function owner(id, monitors, by_connector)
  if id < 1 then
    return nil
  end
  local target_block = block_of_id(id)
  for _, monitor in ipairs(monitors) do
    if by_connector[monitor.name] == target_block then
      return monitor
    end
  end
  return nil
end

local function regular(workspace)
  return workspace and not workspace.special and (workspace.id or 0) > 0
end

function M.block_for(monitor)
  if not monitor then
    return 0
  end
  local by_connector = assign(connected())
  return by_connector[monitor.name] or 0
end

function M.workspace_id(monitor, slot)
  local by_connector = assign(connected())
  return (by_connector[monitor.name] or 0) * SLOTS + slot
end

local function first_free(block)
  for id = block * SLOTS + 1, block * SLOTS + SLOTS do
    if not hl.get_workspace(id) then
      return id
    end
  end
  return nil
end

local function home(monitor, block)
  local best = nil
  for _, workspace in ipairs(hl.get_workspaces() or {}) do
    if regular(workspace)
      and block_of_id(workspace.id) == block
      and workspace.monitor
      and workspace.monitor.name == monitor.name
      and (not best or workspace.id < best)
    then
      best = workspace.id
    end
  end
  return best
end

local function show(monitor, id)
  local workspace = hl.get_workspace(id)
  if workspace and workspace.monitor and workspace.monitor.name ~= monitor.name then
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
    workspace = hl.get_workspace(id)
  end

  if workspace and monitor.set_workspace then
    monitor:set_workspace(workspace)
  else
    hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
  end
end

local function settle(monitor, monitors, by_connector)
  local block = by_connector[monitor.name]
  local active = monitor.active_workspace
  if block
    and regular(active)
    and block_of_id(active.id) ~= block
    and (owner(active.id, monitors, by_connector) or (active.windows or 0) == 0)
  then
    local id = home(monitor, block) or first_free(block)
    if id then
      show(monitor, id)
    end
  end
end

local function reclaim(monitor, id)
  local workspace = hl.get_workspace(id)
  if not workspace or (workspace.monitor and workspace.monitor.name == monitor.name) then
    return
  end

  local away = workspace.monitor
  hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
  if away then
    local monitors = connected()
    settle(away, monitors, assign(monitors))
  end
end

local function relocate(workspace, id, monitor)
  local old = workspace.id
  if old == id then
    return true
  end

  local target = hl.get_workspace(id)
  if not target then
    renumber(workspace, id)
    return true
  end

  if not regular(target) or (target.windows or 0) > 0 or merged[id] then
    return false
  end

  local dest = monitor or workspace.monitor
  local prev_active = dest and dest.active_workspace and dest.active_workspace.id
  local was_active = prev_active == old

  if dest and (not target.monitor or target.monitor.name ~= dest.name) then
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = dest.name }))
    target = hl.get_workspace(id)
  end

  if target
    and not target.is_persistent
    and dest
    and dest.active_workspace
    and dest.active_workspace.id == id
    and workspace.monitor
    and workspace.monitor.name == dest.name
  then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(old) }))
    target = hl.get_workspace(id)
  end

  if not target then
    local current_workspace = hl.get_workspace(old)
    if current_workspace then
      renumber(current_workspace, id)
    end
    if prev_active and prev_active ~= id and prev_active ~= old then
      local previous = hl.get_workspace(prev_active)
      if previous
        and previous.monitor
        and dest
        and previous.monitor.name == dest.name
        and dest.active_workspace
        and dest.active_workspace.id ~= prev_active
      then
        hl.dispatch(hl.dsp.focus({ workspace = tostring(prev_active) }))
      end
    end
    return true
  end

  local group_on_move = hl.get_config and hl.get_config("group.group_on_movetoworkspace") == true
  if group_on_move then
    hl.config({ group = { group_on_movetoworkspace = false } })
  end

  local ok, err = pcall(function()
    for _, window in ipairs(hl.get_workspace_windows(tostring(old)) or {}) do
      if not window.workspace or window.workspace.id ~= id then
        hl.dispatch(hl.dsp.window.move({
          workspace = tostring(id),
          follow = false,
          window = "address:" .. window.address,
        }))
      end
    end
  end)

  if group_on_move then
    hl.config({ group = { group_on_movetoworkspace = true } })
  end

  if not ok then
    error(err, 0)
  end

  carry_merged(old, id)

  if was_active then
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
  end

  return true
end

local function adopt(workspace, block)
  local wanted = block * SLOTS + ((workspace.id - 1) % SLOTS) + 1
  local candidates = { wanted }
  for slot = 1, SLOTS do
    candidates[#candidates + 1] = block * SLOTS + slot
  end

  for _, id in ipairs(candidates) do
    if relocate(workspace, id) then
      return id
    end
  end
  return nil
end

local function append_slot(block)
  local highest = block * SLOTS
  for _, workspace in ipairs(hl.get_workspaces() or {}) do
    if regular(workspace) and block_of_id(workspace.id) == block and workspace.id > highest then
      highest = workspace.id
    end
  end

  if highest < block * SLOTS + SLOTS then
    return highest + 1
  end
  return first_free(block)
end

local function target_monitor(name)
  if name and hl.get_monitor then
    return hl.get_monitor(name)
  end
  if hl.get_active_monitor then
    return hl.get_active_monitor()
  end
  return nil
end

function M.focus(slot, monitor_name)
  return function()
    if not (hl and hl.get_monitors) then
      hl.dispatch(hl.dsp.focus({ workspace = slot }))
      return
    end
    local monitor = target_monitor(monitor_name)
    if not monitor then
      return
    end
    if not monitor.focused then
      hl.dispatch(hl.dsp.focus({ monitor = monitor.name }))
    end
    local id = M.workspace_id(monitor, slot)
    reclaim(monitor, id)
    hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
  end
end

function M.move_window(slot, follow)
  return function()
    if not (hl and hl.get_monitors and hl.get_active_window) then
      hl.dispatch(hl.dsp.window.move({ workspace = slot }))
      return
    end
    local window = hl.get_active_window()
    local monitor = hl.get_active_monitor()
    if not window or not monitor then
      return
    end
    local id = M.workspace_id(monitor, slot)
    reclaim(monitor, id)
    hl.dispatch(hl.dsp.window.move({
      workspace = tostring(id),
      follow = follow ~= false,
      window = "address:" .. window.address,
    }))
  end
end

function M.move_to_monitor(direction)
  return function()
    if not (hl and hl.get_active_workspace and hl.get_monitor) then
      return
    end
    local workspace = hl.get_active_workspace()
    if not regular(workspace) then
      return
    end
    local target = hl.get_monitor(direction)
    if not target then
      return
    end

    local id = workspace.id
    local from = hl.get_active_monitor()
    local focused = hl.get_active_window and hl.get_active_window() or nil
    hl.dispatch(hl.dsp.workspace.move({ monitor = target.name }))

    local moved = hl.get_workspace(id)
    if not moved or not moved.monitor or (from and moved.monitor.name == from.name) then
      return
    end

    if merged[id] then
      merged[id] = nil
      save_merged()
    end

    local monitors = connected()
    local by_connector = assign(monitors)
    local block = by_connector[moved.monitor.name]
    if block and block_of_id(id) ~= block then
      id = adopt(moved, block) or id
    end
    if from then
      settle(from, monitors, by_connector)
    end

    local window = focused and hl.get_window and hl.get_window("address:" .. focused.address) or nil
    if window and window.workspace and window.workspace.id == id then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
    else
      hl.dispatch(hl.dsp.focus({ workspace = tostring(id) }))
    end
  end
end

function M.move_window_to_monitor(direction)
  return function()
    if not (hl and hl.get_monitor) then
      return
    end
    local target = hl.get_monitor(direction)
    if target then
      hl.dispatch(hl.dsp.window.move({ monitor = target.name }))
    end
  end
end

function M.reconcile(added, gone)
  if not (hl and hl.get_monitors and hl.get_workspaces and hl.get_workspace) then
    return
  end

  local monitors = connected(gone)
  if #monitors == 0 then
    return
  end

  local by_connector, identities = assign(monitors)
  local focused_window = hl.get_active_window and hl.get_active_window() or nil
  local focused_monitor = hl.get_active_monitor and hl.get_active_monitor() or nil
  local focused_name = focused_monitor and focused_monitor.name
  local changed = false

  local function own_views()
    for _, monitor in ipairs(monitors) do
      local block = by_connector[monitor.name]
      local active = monitor.active_workspace
      local own = regular(active) and block_of_id(active.id) == block
      local guest = regular(active)
        and not owner(active.id, monitors, by_connector)
        and monitor.name ~= added
        and (active.windows or 0) > 0

      if not own and not guest then
        show(monitor, home(monitor, block) or (block * SLOTS + 1))
        changed = true
      end
    end
  end

  local function place()
    for _, workspace in ipairs(hl.get_workspaces() or {}) do
      if regular(workspace) and workspace.monitor and (workspace.windows or 0) > 0 then
        local home_monitor = owner(workspace.id, monitors, by_connector)
        if home_monitor and home_monitor.name ~= workspace.monitor.name then
          local here = by_connector[workspace.monitor.name]
          if added or not here or not adopt(workspace, here) then
            hl.dispatch(hl.dsp.workspace.move({
              workspace = tostring(workspace.id),
              monitor = home_monitor.name,
            }))
          end
          changed = true
        end
      end
    end
  end

  local function restore()
    local ids = {}
    for id in pairs(merged) do
      ids[#ids + 1] = id
    end
    table.sort(ids)

    local fallback = {}

    for _, id in ipairs(ids) do
      local origin = merged[id]
      local monitor = nil
      for _, candidate in ipairs(monitors) do
        if identities[candidate.name] == origin.identity then
          monitor = candidate
        end
      end

      if monitor then
        merged[id] = nil
        save_merged()

        local workspace = hl.get_workspace(id)
        if regular(workspace) then
          if not workspace.monitor or workspace.monitor.name ~= monitor.name then
            hl.dispatch(hl.dsp.workspace.move({
              workspace = tostring(id),
              monitor = monitor.name,
            }))
            workspace = hl.get_workspace(id)
          end

          if regular(workspace) then
            local restored = block_of_id(origin.id) == by_connector[monitor.name]
              and relocate(workspace, origin.id, monitor)
            if not restored and block_of_id(id) ~= by_connector[monitor.name] then
              fallback[#fallback + 1] = { id = id, monitor = monitor }
            end
            changed = true
          end
        end
      end
    end

    for _, pending in ipairs(fallback) do
      local workspace = hl.get_workspace(pending.id)
      if regular(workspace) then
        adopt(workspace, by_connector[pending.monitor.name])
      end
    end
  end

  local function merge()
    local guests = {}
    for _, workspace in ipairs(hl.get_workspaces() or {}) do
      if regular(workspace)
        and workspace.monitor
        and (workspace.windows or 0) > 0
        and not owner(workspace.id, monitors, by_connector)
        and by_connector[workspace.monitor.name]
      then
        guests[#guests + 1] = workspace
      end
    end
    table.sort(guests, function(left, right)
      return left.id < right.id
    end)

    for _, workspace in ipairs(guests) do
      local old = workspace.id
      local id = append_slot(by_connector[workspace.monitor.name])
      if id then
        local origin = merged[old]
        local identity = identity_of_block(block_of_id(old))
        if not origin and identity then
          merged[old] = { id = old, identity = identity }
        end
        renumber(workspace, id)
        save_merged()
        changed = true
      end
    end
  end

  restore()

  if added then
    own_views()
  end
  place()
  merge()
  own_views()

  if changed then
    local window = focused_window and hl.get_window and hl.get_window("address:" .. focused_window.address) or nil
    local workspace = window and window.workspace or nil

    if focused_monitor and window then
      hl.dispatch(hl.dsp.focus({ window = "address:" .. window.address }))
    elseif regular(workspace) and workspace.monitor and workspace.monitor.set_workspace then
      workspace.monitor:set_workspace(workspace)
    elseif focused_name and focused_name ~= gone and hl.get_monitor and hl.get_monitor(focused_name) then
      hl.dispatch(hl.dsp.focus({ monitor = focused_name }))
    end
  end
end

if hl and hl.on and not _G.NIXOS_HYPR_RELOADING then
  hl.on("hyprland.start", function()
    merged = {}
    save_merged()

    local monitors = connected()
    local identities = identities_of(monitors)
    local present = {}
    for _, identity in pairs(identities) do
      present[identity] = true
    end

    if prune_ephemeral(present) and #monitors == 0 then
      save(monitors, identities)
    end

    M.reconcile()
  end)

  hl.on("workspace.created", function(workspace)
    if workspace and merged[workspace.id] then
      merged[workspace.id] = nil
      save_merged()
    end
  end)

  hl.on("config.reloaded", function()
    M.reconcile()
  end)

  hl.on("monitor.added", function(monitor)
    local name = monitor and monitor.name
    if name then
      pending_removals[name] = nil
    end
    M.reconcile(name)
  end)

  hl.on("monitor.removed", function(monitor)
    local name = monitor and monitor.name
    if not name then
      return
    end

    local function reconcile_removal()
      if pending_removals[name] ~= reconcile_removal then
        return
      end
      pending_removals[name] = nil
      M.reconcile(nil, name)
    end

    pending_removals[name] = reconcile_removal
    if hl.timer then
      hl.timer(reconcile_removal, { type = "oneshot", timeout = 1 })
    else
      reconcile_removal()
    end
  end)
end

return M
