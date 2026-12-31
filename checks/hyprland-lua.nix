{
  lib,
  pkgs,
  pkgsWithOverlay,
  vmCfg,
  physicalCfg,
  nvidiaCfg,
  hybridCfg,
  wallpaper,
}: let
  renderHyprConfigTree = name: hmCfg: let
    hyprFiles = lib.filterAttrs (n: _: lib.hasPrefix "hypr/" n) hmCfg.xdg.configFile;
    copyCmds = lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        relPath: fileCfg: let
          src =
            if fileCfg.source != null
            then fileCfg.source
            else pkgs.writeText (baseNameOf relPath) fileCfg.text;
        in ''
          mkdir -p "$out/$(dirname ${lib.escapeShellArg relPath})"
          cp ${lib.escapeShellArg "${src}"} "$out/${relPath}"
        ''
      )
      hyprFiles
    );
  in
    pkgs.runCommand "hypr-lua-tree-${name}" {} ''
      mkdir -p $out
      ${copyCmds}
    '';

  vmHm = vmCfg.home-manager.users.${vmCfg.nixos.user};
  physicalHm = physicalCfg.home-manager.users.${physicalCfg.nixos.user};
  nvidiaHm = nvidiaCfg.home-manager.users.${nvidiaCfg.nixos.user};
  hybridHm = hybridCfg.home-manager.users.${hybridCfg.nixos.user};

  vmReloadShell = builtins.head (builtins.filter (p: (p.pname or p.name or "") == "nixos-reload-shell") vmHm.home.packages);

  vmHyprTree = renderHyprConfigTree "vm" vmHm;
  physicalHyprTree = renderHyprConfigTree "physical" physicalHm;
  nvidiaHyprTree = renderHyprConfigTree "nvidia" nvidiaHm;
  hybridHyprTree = renderHyprConfigTree "hybrid" hybridHm;

  luaHarness = pkgs.writeText "hyprland-lua-harness.lua" ''
    local config_dir = assert(arg[1], "missing config dir")
    local expect_profile = assert(arg[2], "missing expected profile (vm|physical)")
    local expect_colors_mode = assert(arg[3], "missing expected colors mode (absent|present)")

    package.path = config_dir .. "/hypr/?.lua;" .. config_dir .. "/hypr/?/init.lua;" .. package.path

    local state = {
      config = {},
      monitors = {},
      envs = {},
      binds = {},
      workspace_rules = {},
      window_rules = {},
      layer_rules = {},
      gestures = {},
      devices = {},
      curves = {},
      animations = {},
      events = {},
      submaps = {},
    }

    local mock_config_present = {
      ["misc.bell_sound"] = "",
    }
    local mock_ws = { id = 1, tiledLayout = "dwindle" }
    local mock_ws_windows = {
      { address = "0x1", floating = false, fullscreen = 0, pinned = false, tags = {} },
    }

    local function deep_merge(dst, src)
      for k, v in pairs(src) do
        if type(v) == "table" and type(dst[k]) == "table" and #v == 0 and #dst[k] == 0 then
          deep_merge(dst[k], v)
        else
          dst[k] = v
        end
      end
    end

    local function get_nested(tbl, path)
      local cur = tbl
      for seg in path:gmatch("[^.]+") do
        if type(cur) ~= "table" then
          return nil
        end
        cur = cur[seg]
      end
      return cur
    end

    local function make_dsp(name)
      return setmetatable({}, {
        __index = function(_, k)
          return make_dsp(name .. "." .. k)
        end,
        __call = function(_, ...)
          local args = { ... }
          if name == "hl.dsp.window.fullscreen" and type(args[1]) == "table" and args[1].mode ~= nil then
            assert(
              args[1].mode == "fullscreen" or args[1].mode == "maximized",
              "hl.dsp.window.fullscreen: invalid mode " .. tostring(args[1].mode)
            )
          end
          return { dispatcher = name, args = args }
        end,
      })
    end

    local exec_cmds = {}
    local dispatched = {}
    local active_submap = nil
    _G.hl = {
      config = function(tbl)
        assert(type(tbl) == "table", "hl.config expects a table")
        deep_merge(state.config, tbl)
      end,
      get_config = function(path)
        assert(type(path) == "string", "hl.get_config expects string path")
        local val = get_nested(state.config, path)
        if val ~= nil then
          return val
        end
        return mock_config_present[path]
      end,
      get_active_workspace = function()
        return mock_ws
      end,
      get_workspace_windows = function(_)
        return mock_ws_windows
      end,
      workspace_rule = function(spec)
        assert(type(spec) == "table", "hl.workspace_rule expects table")
        table.insert(state.workspace_rules, spec)
      end,
      monitor = function(spec)
        assert(type(spec) == "table" and spec.output ~= nil, "hl.monitor expects table with output")
        table.insert(state.monitors, spec)
      end,
      env = function(k, v)
        assert(type(k) == "string" and k ~= "", "hl.env expects non-empty key")
        state.envs[k] = v
      end,
      bind = function(keys, action, opts)
        assert(type(keys) == "string" and keys ~= "", "hl.bind expects non-empty keys string")
        assert(action ~= nil, "hl.bind expects action for " .. keys)
        local entry = { keys = keys, action = action, opts = opts or {} }
        if active_submap then
          state.submaps[active_submap] = state.submaps[active_submap] or {}
          table.insert(state.submaps[active_submap], entry)
        else
          table.insert(state.binds, entry)
        end
        return {
          unbind = function() end,
          set_enabled = function() end,
        }
      end,
      define_submap = function(name, reset_or_fn, fn)
        assert(type(name) == "string" and name ~= "", "hl.define_submap expects non-empty name")
        local body = type(reset_or_fn) == "function" and reset_or_fn or fn
        assert(type(body) == "function", "hl.define_submap expects callback function")
        local prev = active_submap
        active_submap = name
        state.submaps[name] = state.submaps[name] or {}
        body()
        active_submap = prev
      end,
      window_rule = function(spec)
        assert(type(spec) == "table", "hl.window_rule expects table")
        table.insert(state.window_rules, spec)
        return { set_enabled = function() end }
      end,
      layer_rule = function(spec)
        assert(type(spec) == "table", "hl.layer_rule expects table")
        table.insert(state.layer_rules, spec)
        return { set_enabled = function() end }
      end,
      gesture = function(spec)
        assert(type(spec) == "table", "hl.gesture expects table")
        table.insert(state.gestures, spec)
      end,
      device = function(spec)
        assert(type(spec) == "table" and type(spec.name) == "string", "hl.device expects table with name")
        table.insert(state.devices, spec)
      end,
      curve = function(name, spec)
        assert(type(name) == "string" and type(spec) == "table", "hl.curve expects name and table")
        state.curves[name] = spec
      end,
      animation = function(spec)
        assert(type(spec) == "table" and type(spec.leaf) == "string", "hl.animation expects table with leaf")
        table.insert(state.animations, spec)
      end,
      on = function(event, cb)
        assert(type(event) == "string" and type(cb) == "function", "hl.on expects event and callback")
        state.events[event] = state.events[event] or {}
        table.insert(state.events[event], cb)
        return { remove = function() end, is_active = function() return true end }
      end,
      exec_cmd = function(cmd)
        table.insert(exec_cmds, cmd)
      end,
      dispatch = function(d)
        table.insert(dispatched, d)
      end,
      dsp = make_dsp("hl.dsp"),
    }

    assert(loadfile(config_dir .. "/hypr/hyprland.lua"))()

    -- Verify core config invariants
    assert(state.config.misc and state.config.misc.disable_autoreload == true, "misc.disable_autoreload must be true")
    local expected_gaps_in = (expect_profile == "physical") and ${toString physicalCfg.nixos.hyprland.gapsIn} or ${toString vmCfg.nixos.hyprland.gapsIn}
    local expected_gaps_out = (expect_profile == "physical") and ${toString physicalCfg.nixos.hyprland.gapsOut} or ${toString vmCfg.nixos.hyprland.gapsOut}
    assert(state.config.general and state.config.general.gaps_in == expected_gaps_in, "general.gaps_in mismatch")
    assert(state.config.general.gaps_out == expected_gaps_out, "general.gaps_out mismatch")
    assert(state.config.general.border_size == 0, "general.border_size must be 0")
    assert(state.config.general.layout == "dwindle", "general.layout must be dwindle")
    assert(state.config.decoration and state.config.decoration.rounding == 12, "decoration.rounding must be 12")
    assert(state.config.decoration.rounding_power == 2.5, "decoration.rounding_power must be 2.5")
    assert(state.config.decoration.active_opacity == 1.0, "decoration.active_opacity must be 1.0")
    assert(state.config.decoration.inactive_opacity == 1.0, "decoration.inactive_opacity must be 1.0")
    assert(state.config.decoration.dim_inactive == true, "decoration.dim_inactive must be true")
    assert(state.config.decoration.dim_strength == 0.07, "decoration.dim_strength must be 0.07")
    assert(state.config.decoration.dim_special == 0.35, "decoration.dim_special must be 0.35")
    assert(state.config.input and state.config.input.kb_options == "", "input.kb_options must be empty string")
    assert(state.config.input.kb_layout == "us", "input.kb_layout must be us")
    assert(state.config.input.repeat_delay == 300, "input.repeat_delay must be 300")
    assert(state.config.input.repeat_rate == 50, "input.repeat_rate must be 50")

    -- Verify T10 reliability invariants across all profiles
    assert(state.config.misc.vrr == 0, "misc.vrr must be 0")
    assert(state.config.misc.anr_missed_pings == 3, "misc.anr_missed_pings must be 3")
    assert(state.config.misc.on_focus_under_fullscreen == 1, "misc.on_focus_under_fullscreen must be 1")
    assert(state.config.misc.bell_sound == "none", "misc.bell_sound must be 'none' when supported")
    assert(state.config.cursor and state.config.cursor.sync_gsettings_theme == false, "cursor.sync_gsettings_theme must be false")
    assert(state.config.render and state.config.render.cm_auto_hdr == 0, "render.cm_auto_hdr must be 0")
    assert(state.config.binds and state.config.binds.hide_special_on_workspace_change == true, "binds.hide_special_on_workspace_change must be true")
    assert(state.config.general.extend_border_grab_area == 8, "general.extend_border_grab_area must be 8")
    assert(state.config.general.hover_icon_on_border == true, "general.hover_icon_on_border must be true")

    -- Verify springy M3 curves and snappier animations
    local function assert_curve(name, p1x, p1y, p2x, p2y)
      local c = state.curves[name]
      assert(c and c.type == "bezier" and type(c.points) == "table", "missing bezier curve: " .. name)
      assert(
        c.points[1][1] == p1x and c.points[1][2] == p1y and c.points[2][1] == p2x and c.points[2][2] == p2y,
        "unexpected control points for curve: " .. name
      )
    end
    assert_curve("expressiveFastSpatial", 0.42, 1.67, 0.21, 0.90)
    assert_curve("expressiveSlowSpatial", 0.39, 1.29, 0.35, 0.98)
    assert_curve("expressiveDefaultSpatial", 0.38, 1.21, 0.22, 1.00)
    assert_curve("m3EmphasizedDecel", 0.05, 0.7, 0.1, 1.0)
    assert_curve("m3EmphasizedAccel", 0.3, 0.0, 0.8, 0.15)
    assert_curve("menu_decel", 0.1, 1.0, 0.0, 1.0)
    assert_curve("menu_accel", 0.52, 0.03, 0.72, 0.08)
    assert(state.curves["stall"] == nil, "negative-Y stall curve must be removed")

    local anim_by_leaf = {}
    for _, a in ipairs(state.animations) do
      anim_by_leaf[a.leaf] = a
    end
    local function assert_anim(leaf, speed, bezier, style)
      local a = anim_by_leaf[leaf]
      assert(a and a.enabled == true, "missing or disabled animation leaf: " .. leaf)
      assert(a.speed == speed, leaf .. " speed mismatch: got " .. tostring(a.speed) .. ", expected " .. tostring(speed))
      assert(a.bezier == bezier, leaf .. " bezier mismatch: got " .. tostring(a.bezier) .. ", expected " .. tostring(bezier))
      if style ~= nil then
        assert(a.style == style, leaf .. " style mismatch: got " .. tostring(a.style) .. ", expected " .. tostring(style))
      end
    end
    assert_anim("windowsIn", 3.0, "m3EmphasizedDecel", "popin 80%")
    assert_anim("windowsOut", 2.0, "m3EmphasizedDecel", "popin 90%")
    assert_anim("windowsMove", 3.0, "m3EmphasizedDecel", "slide")
    assert_anim("layersIn", 2.7, "m3EmphasizedDecel", "popin 93%")
    assert_anim("layersOut", 2.4, "menu_accel", "popin 94%")
    assert_anim("fadeLayersIn", 2.7, "m3EmphasizedDecel")
    assert_anim("fadeLayersOut", 2.4, "m3EmphasizedAccel")
    assert_anim("workspaces", 4.0, "menu_decel", "slidefade 15%")
    assert_anim("specialWorkspace", 2.8, "m3EmphasizedDecel", "slidevert")
    assert_anim("zoomFactor", 3.0, "m3EmphasizedDecel")
    assert(anim_by_leaf["monitorAdded"] and anim_by_leaf["monitorAdded"].enabled == false, "monitorAdded animation must be disabled")

    -- Verify color loading (absent fallback vs present runtime file)
    local active_col = state.config.general.col and state.config.general.col.active_border
    assert(type(active_col) == "table" and type(active_col.colors) == "table" and #active_col.colors == 2, "active_border colors table missing")
    assert(type(state.config.general.col.inactive_border) == "string", "inactive_border missing")
    assert(type(state.config.decoration.shadow.color) == "string", "shadow.color missing")

    if expect_colors_mode == "present" then
      local state_home = assert(os.getenv("XDG_STATE_HOME"))
      local loaded = assert(dofile(state_home .. "/nixos/generated/hyprland-colors.lua"))
      assert(active_col.colors[1] == loaded.active_border[1], "active_border[1] did not come from hyprland-colors.lua")
      assert(active_col.colors[2] == loaded.active_border[2], "active_border[2] did not come from hyprland-colors.lua")
      assert(state.config.general.col.inactive_border == loaded.inactive_border, "inactive_border did not come from hyprland-colors.lua")
      assert(state.config.decoration.shadow.color == loaded.shadow_color, "shadow.color did not come from hyprland-colors.lua")
    end

    -- Verify startup hook registered and runs cleanly
    assert(state.events["hyprland.start"] and #state.events["hyprland.start"] >= 1, "hl.on('hyprland.start') must be registered")
    for _, cb in ipairs(state.events["hyprland.start"]) do
      cb()
    end
    local joined_exec = table.concat(exec_cmds, "\n")
    local startup_exec = nil
    for _, cmd in ipairs(exec_cmds) do
      if cmd:find("nixos%-hypr%-start", 1) then
        startup_exec = cmd
      end
    end
    assert(startup_exec, "startup hook must include socket readiness and session marker guard")
    local env_pos = startup_exec:find("NIXOS_POWER_BACKEND", 1)
    local dbus_pos = startup_exec:find("dbus%-update%-activation%-environment", 1)
    assert(dbus_pos, "startup hook must invoke dbus-update-activation-environment")
    assert(env_pos, "startup hook must export NIXOS_POWER_BACKEND")
    assert(env_pos < dbus_pos, "startup hook must export shellEnv BEFORE dbus-update-activation-environment")
    assert(joined_exec:find("systemctl %-%-user import%-environment", 1), "startup hook must invoke systemctl --user import-environment")
    assert(startup_exec:find("cliphist", 1) and startup_exec:find("wl%-paste", 1), "startup hook must start wl-paste --watch cliphist store")
    assert(startup_exec:find("x%-kde%-passwordManagerHint", 1), "startup hook must filter x-kde-passwordManagerHint out of cliphist")
    assert(startup_exec:find("quickshell", 1), "startup hook must launch wrapped quickshell Desktop Shell")
    assert(startup_exec:find("WAYLAND_DISPLAY", 1), "startup hook must include WAYLAND_DISPLAY socket readiness")

    -- Exercise any function-valued keybinds (e.g. ALT+TAB) to catch runtime Lua errors
    for _, b in ipairs(state.binds) do
      if type(b.action) == "function" then
        b.action()
      end
    end
    assert(#dispatched >= 4, "function-valued keybinds should invoke hl.dispatch")

    -- Verify profile-specific assertions
    local function assert_ii_blur(profile, expected_enabled)
      local b = state.config.decoration.blur
      if expected_enabled == nil then expected_enabled = true end
      assert(b.enabled == expected_enabled, profile .. " blur.enabled mismatch (expected " .. tostring(expected_enabled) .. ", got " .. tostring(b.enabled) .. ")")
      assert(b.size == 10, "blur.size must be 10")
      assert(b.passes == 3, "blur.passes must be 3")
      assert(b.xray == false, "blur.xray must be false")
      assert(b.contrast == 0.89, "blur.contrast must be 0.89")
      assert(b.vibrancy == 0.5, "blur.vibrancy must be 0.5")
      assert(b.noise == 0.05, "blur.noise must be 0.05")
      assert(b.special == true, "blur.special must be true")
      assert(b.ignore_opacity == false, "blur.ignore_opacity must be false")
      assert(b.new_optimizations == true, "blur.new_optimizations must be true")
    end

    if expect_profile == "vm" then
      assert(state.config.quirks and state.config.quirks.skip_non_kms_dmabuf_formats == false, "vm must set quirks.skip_non_kms_dmabuf_formats = false")
      assert(state.config.cursor and state.config.cursor.no_hardware_cursors == 1, "vm must set cursor.no_hardware_cursors = 1")
      assert(state.config.render and state.config.render.direct_scanout == 0, "vm must set render.direct_scanout = 0")
      assert(state.config.decoration.blur.enabled == false, "vm must disable blur by default")
      assert(state.config.decoration.shadow.enabled == false, "vm must disable shadow by default")
      local found_mon = false
      for _, m in ipairs(state.monitors) do
        if m.output == "Virtual-1" and m.mode == "1920x1080@60" and m.position == "auto" and tostring(m.scale) == "1" then
          found_mon = true
        end
      end
      assert(found_mon, "vm must configure Virtual-1, 1920x1080@60, auto, 1")
    elseif expect_profile == "physical" then
      assert_ii_blur("physical", ${
      if physicalCfg.nixos.hyprland.blur.enable
      then "true"
      else "false"
    })
      assert(state.config.decoration.shadow.enabled == ${
      if physicalCfg.nixos.hyprland.shadow.enable
      then "true"
      else "false"
    }, "physical shadow.enabled mismatch")
      assert(state.config.decoration.shadow.range == 8, "shadow.range must be 8")
      assert(state.config.decoration.shadow.render_power == 4, "shadow.render_power must be 4")
      assert(state.config.input.sensitivity == 0.0, "input.sensitivity must be 0.0")
      assert(state.config.input.scroll_factor == 1.0, "input.scroll_factor must be 1.0")
      assert(state.config.input.touchpad and state.config.input.touchpad.natural_scroll == true, "touchpad.natural_scroll must be true")
      assert(state.config.input.touchpad.tap_to_click == true, "touchpad.tap_to_click must be true")
      assert(state.config.input.touchpad.disable_while_typing == true, "touchpad.disable_while_typing must be true")
      assert(state.config.input.touchpad.clickfinger_behavior == true, "touchpad.clickfinger_behavior must be true")
      assert(state.config.input.touchpad.scroll_factor == 1.1, "touchpad.scroll_factor must be 1.1")
      local found_touchpad_device = false
      for _, d in ipairs(state.devices) do
        if d.name == "elan07ac:00-04f3:31ec-touchpad" and d.sensitivity == 0.3 then
          found_touchpad_device = true
        end
      end
      assert(found_touchpad_device, "Missing elan07ac:00-04f3:31ec-touchpad sensitivity = 0.3 device override")
      local found_workspace_gesture = false
      local found_pinch_gesture = false
      local found_overview_up = false
      local found_overview_down = false
      for _, g in ipairs(state.gestures) do
        if g.fingers == 3 and g.direction == "horizontal" and g.action == "workspace" then
          found_workspace_gesture = true
        elseif g.fingers == 3 and g.direction == "pinch" and g.action == "fullscreen" then
          found_pinch_gesture = true
        elseif g.fingers == 4 and (g.direction == "up" or g.direction == "down") then
          assert(type(g.action) == "function", "4-finger " .. g.direction .. " gesture action must be a function")
          local before = #dispatched
          g.action()
          assert(#dispatched == before + 1, "4-finger " .. g.direction .. " gesture must dispatch exactly one action")
          local d = dispatched[#dispatched]
          assert(
            d.dispatcher == "hl.dsp.exec_cmd" and type(d.args[1]) == "string" and d.args[1]:find("overview toggle", 1, true),
            "4-finger " .. g.direction .. " gesture must dispatch overview toggle"
          )
          if g.direction == "up" then
            found_overview_up = true
          else
            found_overview_down = true
          end
        end
      end
      assert(found_workspace_gesture, "physical must register 3-finger horizontal workspace gesture")
      assert(found_pinch_gesture, "physical must register 3-finger pinch fullscreen gesture")
      assert(found_overview_up, "physical must register 4-finger up overview toggle gesture")
      assert(found_overview_down, "physical must register 4-finger down overview toggle gesture")
      local found_mon = false
      for _, m in ipairs(state.monitors) do
        if m.output == "eDP-1" and m.mode == "1920x1200@60" and m.position == "0x0" and tostring(m.scale) == "1.20" then
          found_mon = true
        end
      end
      assert(found_mon, "physical must configure eDP-1, 1920x1200@60, 0x0, 1.20")
    elseif expect_profile == "nvidia" then
      assert_ii_blur("nvidia")
      assert(state.config.cursor and state.config.cursor.no_hardware_cursors == 1, "nvidia must set cursor.no_hardware_cursors = 1")
      assert(state.config.input.touchpad and state.config.input.touchpad.clickfinger_behavior == true, "nvidia touchpad.clickfinger_behavior must be true")
    elseif expect_profile == "hybrid" then
      assert_ii_blur("hybrid")
      assert(state.config.cursor and state.config.cursor.no_hardware_cursors == 2, "hybrid must set cursor.no_hardware_cursors = 2")
      assert(state.config.input.touchpad and state.config.input.touchpad.clickfinger_behavior == true, "hybrid touchpad.clickfinger_behavior must be true")
    end

    -- Verify zero duplicate keybindings (normalized modifier set + key)
    local function normalize_chord(raw)
      local parts = {}
      for tok in raw:gmatch("[^+]+") do
        local t = tok:gsub("^%s+", ""):gsub("%s+$", ""):upper()
        if t == "CONTROL" then t = "CTRL" end
        if t ~= "" then
          table.insert(parts, t)
        end
      end
      local key = table.remove(parts)
      table.sort(parts)
      if #parts == 0 then
        return key
      end
      return table.concat(parts, "+") .. "+" .. key
    end

    local seen_binds = {}
    for _, b in ipairs(state.binds) do
      local norm = normalize_chord(b.keys)
      if seen_binds[norm] then
        error("Duplicate keybinding detected: " .. norm .. " (from '" .. b.keys .. "' and '" .. seen_binds[norm] .. "')")
      end
      seen_binds[norm] = b.keys
    end

    -- Verify required bindings are present
    local required = {
      "SUPER+X",
      "SUPER+H", "SUPER+J", "SUPER+K", "SUPER+L",
      "SHIFT+SUPER+H", "SHIFT+SUPER+J", "SHIFT+SUPER+K", "SHIFT+SUPER+L",
      "ALT+SUPER+H", "ALT+SUPER+J", "ALT+SUPER+K", "ALT+SUPER+L",
      "SUPER+SPACE", "SHIFT+SUPER+SPACE",
      "ALT+TAB", "ALT+SUPER+G",
      "PRINT", "SUPER+S", "SHIFT+SUPER+A", "CTRL+SUPER+R",
      "SUPER+RETURN", "SUPER+B", "SUPER+F", "SUPER+Y",
      "CTRL+SUPER+L", "ALT+SPACE", "SHIFT+SUPER+RETURN",
      "SUPER+ESCAPE", "CTRL+SUPER+V", "SUPER+E", "SUPER+TAB",
      "SUPER+C", "SUPER+M", "SHIFT+SUPER+N", "SHIFT+SUPER+W",
      "CTRL+SUPER+W", "CTRL+SUPER+I", "CTRL+SUPER+K", "CTRL+SUPER+COMMA",
      "SUPER+P", "SHIFT+SUPER+P", "XF86DISPLAY", "SUPER+BACKSLASH", "CTRL+SUPER+Z", "CTRL+SHIFT+SUPER+Z", "ALT+CTRL+SUPER+Z",
      "SUPER+Z", "CTRL+SUPER+P", "CTRL+SUPER+C", "SUPER+U", "SUPER+R",
      "SUPER+BRACKETLEFT", "SUPER+BRACKETRIGHT", "ALT+SUPER+BRACKETLEFT", "ALT+SUPER+BRACKETRIGHT",
      "SUPER+GRAVE", "SHIFT+SUPER+GRAVE",
      "ALT+CTRL+SUPER+H", "ALT+CTRL+SUPER+L", "CTRL+SHIFT+SUPER+H", "CTRL+SHIFT+SUPER+L",
      "SHIFT+SUPER+BACKSPACE", "XF86POWEROFF",
      "CAPS_LOCK",
      "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME", "XF86AUDIOMUTE",
      "ALT+XF86AUDIORAISEVOLUME", "ALT+XF86AUDIOLOWERVOLUME", "SHIFT+XF86AUDIOMUTE",
      "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN",
      "ALT+XF86MONBRIGHTNESSUP", "ALT+XF86MONBRIGHTNESSDOWN",
      "SHIFT+XF86MONBRIGHTNESSUP", "SHIFT+XF86MONBRIGHTNESSDOWN",
      "XF86KBDBRIGHTNESSUP", "XF86KBDBRIGHTNESSDOWN", "XF86KBDLIGHTONOFF",
      "XF86TOUCHPADTOGGLE", "XF86TOUCHPADON", "XF86TOUCHPADOFF",
      "XF86PERFORMANCEMODE",
      "XF86AUDIOPLAY", "XF86AUDIOPAUSE", "XF86AUDIONEXT", "XF86AUDIOPREV",
      "SWITCH:ON:LID SWITCH", "SWITCH:OFF:LID SWITCH",
      "SWITCH:ON:APPLE SMC POWER/LID EVENTS", "SWITCH:OFF:APPLE SMC POWER/LID EVENTS",
      "SWITCH:ON:CROS_EC_BUTTONS", "SWITCH:OFF:CROS_EC_BUTTONS",
      "SWITCH:ON:GPIO-KEYS", "SWITCH:OFF:GPIO-KEYS",
    }
    for _, req in ipairs(required) do
      assert(seen_binds[req], "Missing required keybinding: " .. req)
    end

    -- Verify locked / repeating hardware keys and OSD triggers
    local hardware_checks = {}
    local bind_cmds = {}
    local bind_fns = {}
    for _, b in ipairs(state.binds) do
      local chord = normalize_chord(b.keys)
      hardware_checks[chord] = b.opts
      if type(b.action) == "table" and b.action.dispatcher == "hl.dsp.exec_cmd" then
        bind_cmds[chord] = tostring(b.action.args[1] or "")
      elseif type(b.action) == "function" then
        bind_fns[chord] = b.action
      end
    end
    for _, k in ipairs({
      "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME",
      "ALT+XF86AUDIORAISEVOLUME", "ALT+XF86AUDIOLOWERVOLUME",
      "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN",
      "ALT+XF86MONBRIGHTNESSUP", "ALT+XF86MONBRIGHTNESSDOWN",
      "XF86KBDBRIGHTNESSUP", "XF86KBDBRIGHTNESSDOWN",
    }) do
      assert(hardware_checks[k].locked == true and hardware_checks[k].repeating == true, k .. " must be locked and repeating")
    end
    for _, k in ipairs({
      "SHIFT+XF86MONBRIGHTNESSUP", "SHIFT+XF86MONBRIGHTNESSDOWN",
      "XF86AUDIOMUTE", "SHIFT+XF86AUDIOMUTE",
      "XF86AUDIOPLAY", "XF86AUDIOPAUSE", "XF86AUDIONEXT", "XF86AUDIOPREV",
      "XF86KBDLIGHTONOFF", "XF86TOUCHPADTOGGLE", "XF86TOUCHPADON", "XF86TOUCHPADOFF",
      "XF86PERFORMANCEMODE",
      "SWITCH:ON:LID SWITCH", "SWITCH:OFF:LID SWITCH",
      "SWITCH:ON:APPLE SMC POWER/LID EVENTS", "SWITCH:OFF:APPLE SMC POWER/LID EVENTS",
      "SWITCH:ON:CROS_EC_BUTTONS", "SWITCH:OFF:CROS_EC_BUTTONS",
      "SWITCH:ON:GPIO-KEYS", "SWITCH:OFF:GPIO-KEYS",
    }) do
      assert(hardware_checks[k].locked == true, k .. " must be locked")
    end
    assert(hardware_checks["XF86POWEROFF"].locked ~= true, "XF86PowerOff must stay unlocked")
    assert(hardware_checks["CAPS_LOCK"].locked == true and hardware_checks["CAPS_LOCK"].release == true and hardware_checks["CAPS_LOCK"].non_consuming == true, "CAPS_LOCK must be locked, release, and non_consuming")
    assert(bind_cmds["CAPS_LOCK"]:find("osd showCapsLock", 1, true), "CAPS_LOCK must trigger osd showCapsLock")
    for _, k in ipairs({ "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME", "ALT+XF86AUDIORAISEVOLUME", "ALT+XF86AUDIOLOWERVOLUME", "XF86AUDIOMUTE" }) do
      assert(bind_cmds[k]:find("osd showVolume", 1, true), k .. " must trigger osd showVolume")
    end
    assert(bind_cmds["ALT+XF86AUDIORAISEVOLUME"]:find("1%+", 1, true), "ALT volume up must adjust by 1%")
    assert(bind_cmds["ALT+XF86AUDIOLOWERVOLUME"]:find("1%-", 1, true), "ALT volume down must adjust by 1%")
    for _, k in ipairs({ "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN", "ALT+XF86MONBRIGHTNESSUP", "ALT+XF86MONBRIGHTNESSDOWN", "SHIFT+XF86MONBRIGHTNESSUP", "SHIFT+XF86MONBRIGHTNESSDOWN" }) do
      assert(bind_cmds[k]:find("nixos-brightness-display", 1, true), k .. " must invoke nixos-brightness-display")
    end
    assert(bind_cmds["XF86MONBRIGHTNESSUP"]:find("+5%", 1, true), "normal brightness up must adjust by +5%")
    assert(bind_cmds["XF86MONBRIGHTNESSDOWN"]:find("5%-", 1, true), "normal brightness down must adjust by 5%-")
    assert(bind_cmds["ALT+XF86MONBRIGHTNESSUP"]:find("+1%", 1, true), "ALT brightness up must adjust by +1%")
    assert(bind_cmds["ALT+XF86MONBRIGHTNESSDOWN"]:find("1%-", 1, true), "ALT brightness down must adjust by 1%-")
    assert(bind_cmds["SHIFT+XF86MONBRIGHTNESSUP"]:find("100%", 1, true), "SHIFT brightness up must set 100%")
    assert(bind_cmds["SHIFT+XF86MONBRIGHTNESSDOWN"]:find("1%", 1, true), "SHIFT brightness down must set 1%")
    assert(bind_cmds["ALT+SUPER+P"]:find("session toggle", 1, true), "SUPER+ALT+P must route through SessionScreen")
    assert(bind_cmds["ALT+SUPER+R"]:find("session toggle", 1, true), "SUPER+ALT+R must route through SessionScreen")
    assert(bind_cmds["SHIFT+SUPER+C"]:find("session toggle", 1, true), "SUPER+SHIFT+C must route through SessionScreen")
    assert(state.submaps["resize"] and #state.submaps["resize"] >= 18, "resize submap must register HJKL/Arrow/fine/exit binds")

    -- Verify ALT+SHIFT+TAB uses alter_zorder(bottom) instead of bring_to_top
    dispatched = {}
    bind_fns["ALT+SHIFT+TAB"]()
    local rev_has_bottom = false
    local rev_has_top = false
    local rev_has_prev = false
    for _, d in ipairs(dispatched) do
      if d.dispatcher == "hl.dsp.window.alter_zorder" and type(d.args[1]) == "table" and d.args[1].mode == "bottom" then
        rev_has_bottom = true
      elseif d.dispatcher == "hl.dsp.window.bring_to_top" then
        rev_has_top = true
      elseif d.dispatcher == "hl.dsp.window.cycle_next" and d.args[1] == "prev" then
        rev_has_prev = true
      end
    end
    assert(rev_has_bottom and rev_has_prev and not rev_has_top, "ALT+SHIFT+TAB must dispatch alter_zorder(bottom) + cycle_next(prev) without bring_to_top")

    -- Verify zoom binds (SUPER+CTRL+Z, SUPER+CTRL+SHIFT+Z, and SUPER+CTRL+ALT+Z)
    state.config.cursor.zoom_factor = 1
    bind_fns["CTRL+SUPER+Z"]()
    assert(state.config.cursor.zoom_factor == 2, "SUPER+CTRL+Z must increment cursor.zoom_factor")
    for _ = 1, 5 do bind_fns["CTRL+SUPER+Z"]() end
    assert(state.config.cursor.zoom_factor == 4, "SUPER+CTRL+Z must clamp cursor.zoom_factor at 4")
    bind_fns["CTRL+SHIFT+SUPER+Z"]()
    assert(state.config.cursor.zoom_factor == 3, "SUPER+CTRL+SHIFT+Z must decrement cursor.zoom_factor")
    bind_fns["ALT+CTRL+SUPER+Z"]()
    assert(state.config.cursor.zoom_factor == 1, "SUPER+CTRL+ALT+Z must reset cursor.zoom_factor to 1")
    bind_fns["CTRL+SHIFT+SUPER+Z"]()
    assert(state.config.cursor.zoom_factor == 1, "SUPER+CTRL+SHIFT+Z must clamp cursor.zoom_factor at 1")

    -- Verify gaps toggle (SUPER+SHIFT+BACKSPACE)
    local orig_gaps_in = state.config.general.gaps_in
    local orig_gaps_out = state.config.general.gaps_out
    local orig_rounding = state.config.decoration.rounding
    bind_fns["SHIFT+SUPER+BACKSPACE"]()
    local gaps_zeroed = (state.config.general.gaps_in == 0 and state.config.general.gaps_out == 0 and state.config.decoration.rounding == 0)
    bind_fns["SHIFT+SUPER+BACKSPACE"]()
    local gaps_restored = (state.config.general.gaps_in == orig_gaps_in and state.config.general.gaps_out == orig_gaps_out and state.config.decoration.rounding == orig_rounding)
    assert(gaps_zeroed ~= gaps_restored or (orig_gaps_in == 0 and orig_gaps_out == 0 and orig_rounding == 0), "SUPER+SHIFT+BACKSPACE must toggle gaps cleanly")

    -- Verify layout cycling (SUPER+BACKSLASH) cycles dwindle -> floating -> scrolling -> dwindle
    local seen_layouts = {}
    for _, wr in ipairs(state.workspace_rules) do
      if wr.layout then seen_layouts[wr.layout] = true end
    end
    for _ = 1, 3 do
      bind_fns["SUPER+BACKSLASH"]()
      for _, wr in ipairs(state.workspace_rules) do
        if wr.layout then seen_layouts[wr.layout] = true end
      end
    end
    assert(seen_layouts["scrolling"], "SUPER+BACKSLASH must apply scrolling workspace layout")
    assert(seen_layouts["dwindle"], "SUPER+BACKSLASH must cycle back to dwindle workspace layout")
    assert(not seen_binds["SUPER+COMMA"], "Dead SUPER+COMMA settings toggle bind must be removed")
    assert(bind_cmds["CTRL+SUPER+R"] == "qs ipc call capture record", "CTRL+SUPER+R must invoke capture record IPC, got: " .. tostring(bind_cmds["CTRL+SUPER+R"]))
    assert(bind_cmds["SHIFT+SUPER+O"] == "qs ipc call capture qr", "SHIFT+SUPER+O must invoke capture qr IPC, got: " .. tostring(bind_cmds["SHIFT+SUPER+O"]))
    assert(bind_cmds["SUPER+ESCAPE"]:find("session toggle", 1, true), "SUPER+ESCAPE must invoke session toggle, got: " .. tostring(bind_cmds["SUPER+ESCAPE"]))
    assert(not bind_cmds["SUPER+ESCAPE"]:find("launcher power", 1, true), "SUPER+ESCAPE must not invoke launcher power")
    -- Verify SUPER+P stays Pseudo Tile and XF86DISPLAY / SHIFT+SUPER+P are Mirror/Extend toggles
    local super_p_action = nil
    for _, b in ipairs(state.binds) do
      if normalize_chord(b.keys) == "SUPER+P" then
        super_p_action = b.action
        assert(b.opts.description == "Pseudo Tile", "SUPER+P description must stay Pseudo Tile")
      end
    end
    assert(type(super_p_action) == "table" and super_p_action.dispatcher == "hl.dsp.window.pseudo", "SUPER+P must remain hl.dsp.window.pseudo")
    assert(type(bind_fns["XF86DISPLAY"]) == "function", "XF86DISPLAY must be bound to toggle function")
    assert(type(bind_fns["SHIFT+SUPER+P"]) == "function", "SHIFT+SUPER+P must be bound to toggle function")
    assert(bind_fns["XF86DISPLAY"] == bind_fns["SHIFT+SUPER+P"], "XF86DISPLAY and SHIFT+SUPER+P must share display_mode.toggle")

    -- Verify T11 EDID per-monitor workspace blocks, unplug merge, replug restore, and Mirror/Extend toggle
    do
      local t11_state_dir = assert(os.getenv("XDG_STATE_HOME")) .. "/nixos/monitors-test-" .. expect_profile .. "-" .. expect_colors_mode
      os.execute("rm -rf " .. string.format("%q", t11_state_dir))
      local orig_hypr = _G.NIXOS_HYPR
      local copy = {}
      for k, v in pairs(orig_hypr) do copy[k] = v end
      copy.monitorStateDir = t11_state_dir
      copy.monitors = {
        "eDP-1, 1920x1200@60, 0x0, 1.20",
        "HDMI-A-1, 1920x1080@60, 1600x0, 1",
      }
      _G.NIXOS_HYPR = copy

      local sim_monitors = {}
      local sim_workspaces = {}
      local sim_windows = {}
      local sim_timers = {}
      local sim_monitor_calls = {}
      local sim_dispatches = {}
      local sim_events = {}

      local function find_mon(name)
        for _, m in ipairs(sim_monitors) do
          if m.name == name then return m end
        end
        return nil
      end

      local function find_ws(id)
        for _, w in ipairs(sim_workspaces) do
          if w.id == id then return w end
        end
        return nil
      end

      local function make_mon(spec)
        local m = {
          id = spec.id,
          name = spec.name,
          description = spec.description or "",
          is_mirror = spec.is_mirror or false,
          focused = spec.focused or false,
          physical_width = spec.physical_width or 300,
          physical_height = spec.physical_height or 200,
          hardware_details = spec.hardware_details,
          active_workspace = spec.active_workspace,
        }
        function m:set_workspace(ws)
          self.active_workspace = ws
        end
        return m
      end

      local function make_ws(id, mon, windows, special, is_persistent)
        return {
          id = id,
          monitor = mon,
          windows = windows or 0,
          special = special or false,
          is_persistent = is_persistent or false,
        }
      end

      local prev_hl = _G.hl
      _G.hl = {
        dsp = make_dsp("hl.dsp"),
        get_config = function() return nil end,
        config = function() end,
        get_monitors = function() return sim_monitors end,
        get_monitor = function(name) return find_mon(name) end,
        get_active_monitor = function()
          for _, m in ipairs(sim_monitors) do
            if m.focused then return m end
          end
          return sim_monitors[1]
        end,
        get_workspaces = function() return sim_workspaces end,
        get_workspace = function(id) return find_ws(tonumber(id)) end,
        get_active_workspace = function()
          local m = _G.hl.get_active_monitor()
          return m and m.active_workspace or nil
        end,
        get_workspace_windows = function(ws_id)
          local target = tonumber(ws_id)
          local out = {}
          for _, win in ipairs(sim_windows) do
            if win.workspace and win.workspace.id == target then
              out[#out + 1] = win
            end
          end
          return out
        end,
        get_active_window = function() return sim_windows[1] end,
        get_window = function(sel)
          local addr = tostring(sel):match("^address:(.+)$")
          for _, win in ipairs(sim_windows) do
            if win.address == addr then return win end
          end
          return nil
        end,
        monitor = function(spec)
          sim_monitor_calls[#sim_monitor_calls + 1] = spec
        end,
        timer = function(cb, opts)
          sim_timers[#sim_timers + 1] = { cb = cb, opts = opts }
        end,
        on = function(ev, cb)
          sim_events[ev] = sim_events[ev] or {}
          table.insert(sim_events[ev], cb)
        end,
        dispatch = function(d)
          sim_dispatches[#sim_dispatches + 1] = d
          if d.dispatcher == "hl.dsp.workspace.change_id" then
            local a = d.args[1]
            local ws = find_ws(tonumber(a.workspace))
            if ws then ws.id = tonumber(a.id) end
          elseif d.dispatcher == "hl.dsp.workspace.move" then
            local a = d.args[1]
            local ws = find_ws(tonumber(a.workspace))
            local dest = find_mon(a.monitor)
            if ws and dest then ws.monitor = dest end
          elseif d.dispatcher == "hl.dsp.focus" then
            local a = d.args[1]
            if a.monitor then
              for _, m in ipairs(sim_monitors) do
                m.focused = (m.name == a.monitor)
              end
            elseif a.workspace then
              local mon = _G.hl.get_active_monitor()
              local id = tonumber(a.workspace)
              if mon and id then
                local ws = find_ws(id)
                if not ws then
                  ws = make_ws(id, mon, 0)
                  sim_workspaces[#sim_workspaces + 1] = ws
                end
                mon.active_workspace = ws
              end
            end
          end
        end,
      }

      package.loaded["nixos.monitor-workspaces"] = nil
      package.loaded["nixos.display-mode"] = nil
      local mw = require("nixos.monitor-workspaces")
      local dm = require("nixos.display-mode")

      local function fire_event(ev, payload)
        for _, cb in ipairs(sim_events[ev] or {}) do
          cb(payload)
        end
      end

      local function flush_timers()
        local pending = sim_timers
        sim_timers = {}
        for _, t in ipairs(pending) do
          t.cb()
        end
      end

      local function read_file(path)
        local f = io.open(path, "r")
        if not f then return "" end
        local data = f:read("*a") or ""
        f:close()
        return data
      end

      -- Case 1: Internal panel claims block 0 even with a higher Hyprland id; externals get blocks 1 and 2
      local laptop = make_mon({ id = 5, name = "eDP-1", description = "Chimei Innolux 0x1433", focused = true, hardware_details = { backend = "drm" } })
      local dell = make_mon({ id = 1, name = "DP-3", description = "Dell Inc. DELL U2723QE ABC123", hardware_details = { backend = "drm" } })
      local projector = make_mon({ id = 2, name = "HDMI-A-1", description = "Epson Projector 001", hardware_details = { backend = "drm" } })
      sim_monitors = { dell, projector, laptop }
      local ws1 = make_ws(1, laptop, 1)
      local ws12 = make_ws(12, dell, 2)
      local ws21 = make_ws(21, projector, 1)
      laptop.active_workspace = ws1
      dell.active_workspace = ws12
      projector.active_workspace = ws21
      sim_workspaces = { ws1, ws12, ws21 }
      sim_windows = { { address = "0xaaa", workspace = ws1 } }

      mw.reconcile()
      assert(mw.block_for(laptop) == 0, "laptop eDP-1 must claim block 0 regardless of id")
      assert(mw.block_for(dell) == 1, "first external Dell must claim block 1")
      assert(mw.block_for(projector) == 2, "second external Projector must claim block 2")
      assert(mw.workspace_id(laptop, 3) == 3, "laptop slot 3 must be workspace 3")
      assert(mw.workspace_id(dell, 3) == 13, "dell slot 3 must be workspace 13")
      assert(mw.workspace_id(projector, 4) == 24, "projector slot 4 must be workspace 24")

      local saved_blocks = read_file(t11_state_dir .. "/workspaces")
      assert(saved_blocks:find("0\teDP%-1\tChimei Innolux 0x1433", 1), "state file must record laptop block 0")
      assert(saved_blocks:find("1\tDP%-3\tDell Inc%. DELL U2723QE ABC123", 1), "state file must record dell block 1")

      -- Case 2: Unplug Dell -> ws12 merges onto laptop block 0 (slot 2) and records origin in workspaces-merged
      ws12.monitor = laptop
      fire_event("monitor.removed", dell)
      flush_timers()
      assert(ws12.id == 2, "unplugged Dell ws12 must merge onto laptop block slot 2, got " .. tostring(ws12.id))
      local merged_text = read_file(t11_state_dir .. "/workspaces-merged")
      assert(merged_text:find("2\t12\tDell Inc%. DELL U2723QE ABC123", 1), "workspaces-merged must record merged id 2 -> original 12, got: " .. merged_text)

      -- Case 3: Replug Dell on a DIFFERENT connector (USB-C DP-9) -> preserves block 1 AND restores ws2 back to ws12
      local dell_replugged = make_mon({ id = 9, name = "DP-9", description = "Dell Inc. DELL U2723QE ABC123", hardware_details = { backend = "drm" } })
      sim_monitors = { laptop, projector, dell_replugged }
      fire_event("monitor.added", dell_replugged)
      assert(mw.block_for(dell_replugged) == 1, "replugged Dell on DP-9 must keep block 1 via EDID")
      assert(ws12.id == 12, "replugged Dell must restore merged workspace back to id 12, got " .. tostring(ws12.id))
      assert(ws12.monitor.name == "DP-9", "restored workspace must live on replugged DP-9")
      assert(read_file(t11_state_dir .. "/workspaces-merged") == "", "workspaces-merged must be cleared after restore")

      -- Case 4: Duplicate EDID descriptions without serials get distinct #2 identity and keep blocks on unplug
      local dup1 = make_mon({ id = 10, name = "DP-4", description = "Generic Display NOSERIAL", hardware_details = { backend = "drm" } })
      local dup2 = make_mon({ id = 11, name = "DP-5", description = "Generic Display NOSERIAL", hardware_details = { backend = "drm" } })
      sim_monitors = { laptop, dup1, dup2 }
      mw.reconcile()
      local ids_dup = mw.identities()
      assert(ids_dup["DP-4"] == "Generic Display NOSERIAL", "first duplicate keeps base identity")
      assert(ids_dup["DP-5"] == "Generic Display NOSERIAL #2", "second duplicate gets #2 suffix")
      local dup2_block = mw.block_for(dup2)
      sim_monitors = { laptop, dup2 }
      mw.reconcile(nil, "DP-4")
      assert(mw.block_for(dup2) == dup2_block, "unplugging first duplicate must not reassign second duplicate's block")

      -- Case 5: Ephemeral headless output is pruned on hyprland.start when absent
      local headless = make_mon({ id = 12, name = "HEADLESS-1", description = "", physical_width = 0, physical_height = 0, hardware_details = { backend = "headless" } })
      sim_monitors = { laptop, headless }
      mw.reconcile()
      assert(read_file(t11_state_dir .. "/workspaces-ephemeral"):find("HEADLESS%-1", 1), "headless output must be recorded in workspaces-ephemeral")
      sim_monitors = { laptop }
      fire_event("hyprland.start")
      assert(not read_file(t11_state_dir .. "/workspaces"):find("HEADLESS%-1", 1), "absent headless output must be pruned on hyprland.start")

      -- Case 6: Focus action targets focused monitor's block (laptop -> 3, dell -> 13)
      sim_monitors = { laptop, dell_replugged }
      laptop.focused = false
      dell_replugged.focused = true
      sim_dispatches = {}
      mw.focus(3)()
      local focused_ws = nil
      for _, d in ipairs(sim_dispatches) do
        if d.dispatcher == "hl.dsp.focus" and d.args[1].workspace then
          focused_ws = tostring(d.args[1].workspace)
        end
      end
      assert(focused_ws == "13", "focus(3) on block-1 external monitor must focus workspace 13, got " .. tostring(focused_ws))

      -- Case 7: Mirror / Extend toggle — single monitor no-op with subtle OSD
      sim_monitors = { laptop }
      sim_monitor_calls = {}
      sim_dispatches = {}
      assert(dm.toggle() == "single", "single-monitor toggle must return 'single'")
      assert(#sim_monitor_calls == 0, "single-monitor toggle must be a no-op on hl.monitor")
      assert(sim_dispatches[1] and sim_dispatches[1].args[1]:find("osd showDisplay 'single'", 1, true), "single-monitor toggle must dispatch single OSD")

      -- Case 8: Mirror / Extend toggle — multi-monitor Extend -> Mirror -> Extend
      local ext = make_mon({ id = 2, name = "HDMI-A-1", description = "Epson Projector 001", hardware_details = { backend = "drm" } })
      sim_monitors = { laptop, ext }
      sim_monitor_calls = {}
      sim_dispatches = {}
      assert(dm.toggle() == "mirrored", "first toggle with external monitor must return 'mirrored'")
      assert(dm.is_mirrored() == true, "display-mode must report mirrored = true")
      assert(#sim_monitor_calls == 1 and sim_monitor_calls[1].output == "HDMI-A-1" and sim_monitor_calls[1].mirror == "eDP-1", "mirror must set HDMI-A-1 mirror = eDP-1 without touching eDP-1")
      local saw_mirrored_osd = false
      for _, d in ipairs(sim_dispatches) do
        if d.dispatcher == "hl.dsp.exec_cmd" and d.args[1]:find("osd showDisplay 'mirrored'", 1, true) then saw_mirrored_osd = true end
      end
      assert(saw_mirrored_osd, "mirror toggle must show Mirrored OSD")

      sim_monitor_calls = {}
      sim_dispatches = {}
      assert(dm.toggle() == "extended", "second toggle must return 'extended'")
      assert(dm.is_mirrored() == false, "display-mode must report mirrored = false after extend")
      local restored_laptop = false
      local restored_ext = false
      for _, mc in ipairs(sim_monitor_calls) do
        if mc.output == "eDP-1" and mc.mode == "1920x1200@60" and tostring(mc.scale) == "1.20" and mc.mirror == "" then restored_laptop = true end
        if mc.output == "HDMI-A-1" and mc.mirror == "" then restored_ext = true end
      end
      assert(restored_laptop and restored_ext, "extend toggle must restore declarative monitor rules and clear mirror")
      local saw_extended_osd = false
      for _, d in ipairs(sim_dispatches) do
        if d.dispatcher == "hl.dsp.exec_cmd" and d.args[1]:find("osd showDisplay 'extended'", 1, true) then saw_extended_osd = true end
      end
      assert(saw_extended_osd, "extend toggle must show Extended OSD")

      -- Case 9: Projector disconnect while mirrored auto-resets cleanly back to Extend
      assert(dm.toggle() == "mirrored", "re-enter mirror before disconnect test")
      ext.is_mirror = true
      sim_monitor_calls = {}
      sim_dispatches = {}
      fire_event("monitor.removed", ext)
      flush_timers()
      assert(dm.is_mirrored() == false, "disconnecting projector must reset mirrored state to false")
      local laptop_reset = false
      local ext_cleared = false
      for _, mc in ipairs(sim_monitor_calls) do
        if mc.output == "eDP-1" and mc.mode == "1920x1200@60" and tostring(mc.scale) == "1.20" and mc.mirror == "" then laptop_reset = true end
        if mc.output == "HDMI-A-1" and mc.mirror == "" then ext_cleared = true end
      end
      assert(laptop_reset and ext_cleared, "projector disconnect must restore laptop declarative scale and clear mirror on disconnected output")

      -- Case 10: Normal disconnect when NOT mirrored does NOT trigger spurious OSD
      ext.is_mirror = false
      sim_dispatches = {}
      sim_monitor_calls = {}
      assert(dm.reset_if_disconnected("HDMI-A-1") == false, "non-mirrored disconnect must return false")
      assert(#sim_monitor_calls == 0 and #sim_dispatches == 0, "non-mirrored disconnect must not touch monitors or emit OSD")

      _G.hl = prev_hl
      _G.NIXOS_HYPR = orig_hypr
      package.loaded["nixos.monitor-workspaces"] = nil
      package.loaded["nixos.display-mode"] = nil
    end

    -- Verify workspace, window & layer rules
    local has_special_ws_rule = false
    local has_wtv1_ws_rule = false
    local has_f1_ws_rule = false
    for _, wr in ipairs(state.workspace_rules) do
      if wr.workspace == "s[true]" and wr.gaps_out == 75 then
        has_special_ws_rule = true
      elseif wr.workspace == "w[tv1]" and wr.gaps_out == 0 and wr.gaps_in == 0 then
        has_wtv1_ws_rule = true
      elseif wr.workspace == "f[1]" and wr.gaps_out == 0 and wr.gaps_in == 0 then
        has_f1_ws_rule = true
      end
    end
    assert(has_special_ws_rule, "Missing workspace_rule for s[true] gaps_out = 75")
    assert(not has_wtv1_ws_rule, "w[tv1] smart-gaps workspace rule must be removed so single tiled windows keep declarative gaps and rounding")
    assert(has_f1_ws_rule, "Missing edge-to-edge workspace rule for f[1]")

    local has_idle_inhibit = false
    local has_no_screen_share = false
    local rule_by_name = {}
    for _, r in ipairs(state.window_rules) do
      if r.idle_inhibit == "fullscreen" then has_idle_inhibit = true end
      if r.no_screen_share == true then has_no_screen_share = true end
      if r.name then rule_by_name[r.name] = r end
      assert(r.name ~= "desktop-settings", "Dead desktop-settings window rule must be removed")
    end
    assert(has_idle_inhibit, "Missing idle_inhibit = 'fullscreen' window rule")
    assert(has_no_screen_share, "Missing no_screen_share window rule")

    assert(not rule_by_name["no-gaps-wtv1"], "no-gaps-wtv1 window rule must be removed so single tiled windows keep declarative rounding")
    assert(not rule_by_name["terminals-opacity"], "terminals-opacity window rule must be removed to avoid double-multiplying terminal opacity")
    assert(rule_by_name["no-gaps-f1"] and rule_by_name["no-gaps-f1"].border_size == 0 and rule_by_name["no-gaps-f1"].rounding == 0, "Missing no-gaps-f1 window rule")
    assert(rule_by_name["jetbrains"] and rule_by_name["jetbrains"].no_follow_mouse == true, "Missing jetbrains no_follow_mouse window rule")
    assert(rule_by_name["browser-sharing-indicator"] and rule_by_name["browser-sharing-indicator"].workspace == "special silent", "Missing browser sharing special silent rule")
    assert(rule_by_name["polkit-agent"] and rule_by_name["polkit-agent"].match.class == "^(hyprpolkitagent)$" and rule_by_name["polkit-agent"].stay_focused == true, "Missing hyprpolkitagent window rule")
    assert(rule_by_name["pip"] and rule_by_name["pip"].border_size == 0 and rule_by_name["pip"].match.title:find("Bild im Bild", 1, true) and rule_by_name["pip"].match.title:find("画中画", 1, true), "Missing localized PiP rule with border_size = 0")
    assert(rule_by_name["google-meet-pip"] and rule_by_name["google-meet-pip"].border_size == 0 and rule_by_name["google-meet-pip"].match.tag == "chromium-based-browser" and rule_by_name["google-meet-pip"].match.float == true, "Missing Google Meet PiP rule restricted to floating windows")
    assert(rule_by_name["webcam-overlay"] and rule_by_name["webcam-overlay"].float == true and rule_by_name["webcam-overlay"].pin == true and rule_by_name["webcam-overlay"].rounding == 16, "Missing WebcamOverlay PiP rule")
    assert(rule_by_name["steam-games"] and rule_by_name["steam-games"].match.class == "^(steam_app_\\d+|gamescope)$", "steam-games regex must include underscore: steam_app_\\d+")
    assert(rule_by_name["localsend"] and rule_by_name["localsend"].float == true and rule_by_name["localsend"].center == true and rule_by_name["localsend"].size:find("%", 1, true), "Missing LocalSend float/center/% size rule")
    assert(rule_by_name["alacritty-kitty-scroll"] and rule_by_name["alacritty-kitty-scroll"].scroll_touchpad == 1.5, "Missing Alacritty/kitty scroll_touchpad = 1.5 rule")
    assert(rule_by_name["ghostty-scroll"] and rule_by_name["ghostty-scroll"].scroll_touchpad == 0.2, "Missing Ghostty scroll_touchpad = 0.2 rule")
    assert(state.events["window.open"] and #state.events["window.open"] >= 1, "Native Steam game window.open handler must be registered")

    -- Emit key rule regexes to verify PCRE matching with Python in the Nix check runner.
    local dump_path = os.getenv("RULES_DUMP_PATH")
    if dump_path then
      local df = assert(io.open(dump_path, "w"))
      for _, name in ipairs({ "steam-games", "firefox-browser-tag", "browser-sharing-indicator", "file-dialogs", "polkit-agent", "webcam-overlay" }) do
        local m = rule_by_name[name] and rule_by_name[name].match or {}
        df:write(name .. "\t" .. (m.class or "") .. "\t" .. (m.title or "") .. "\t" .. (m.initial_title or "") .. "\n")
      end
      df:close()
    end

    -- Verify Steam game window.open handler skips browsers/terminals/steam client safely
    dispatched = {}
    for _, cb in ipairs(state.events["window.open"]) do
      cb({ class = "steam", pid = 1, floating = false, tags = {} })
      cb({ class = "steam_app_440", pid = 1, floating = false, tags = {} })
      cb({ class = "Alacritty", pid = 1, floating = false, tags = { "terminal*" } })
      cb({ class = "zen", pid = 1, floating = false, tags = { "firefox-based-browser*" } })
      cb({ class = "chromium", pid = 1, floating = false, tags = { "chromium-based-browser*" } })
      cb({ class = "mygame", pid = 1, floating = true, tags = {} })
    end
    assert(#dispatched == 0, "Steam game window.open handler must ignore Steam client, steam_app_*, browsers, terminals, and floating windows")

    -- Verify non-Latin keyboard layout guard & version-guarded misc.bell_sound
    local orig_hypr = _G.NIXOS_HYPR
    local function eval_settings_case(layout, variant, bell_supported)
      state.config = {}
      mock_config_present["misc.bell_sound"] = bell_supported and "" or nil
      local copy = {}
      for k, v in pairs(orig_hypr) do copy[k] = v end
      copy.keyboardLayout = layout
      copy.keyboardVariant = variant
      _G.NIXOS_HYPR = copy
      package.loaded["nixos.settings"] = nil
      require("nixos.settings")
      local res = state.config
      _G.NIXOS_HYPR = orig_hypr
      mock_config_present["misc.bell_sound"] = ""
      return res
    end

    local bell_off = eval_settings_case("us", "", false)
    assert(bell_off.misc.bell_sound == nil, "misc.bell_sound must be omitted when hl.get_config returns nil")

    local bd_cfg = eval_settings_case("bd", "", true)
    assert(bd_cfg.input.kb_layout == "us,bd" and bd_cfg.input.kb_variant == "," and bd_cfg.input.kb_options == "grp:alts_toggle", "bd layout must prepend us + grp:alts_toggle")

    local ru_us_cfg = eval_settings_case("ru,us", "phonetic,dvorak", true)
    assert(ru_us_cfg.input.kb_layout == "us,ru" and ru_us_cfg.input.kb_variant == "dvorak,phonetic" and ru_us_cfg.input.kb_options == "grp:alts_toggle", "ru,us must move existing us and its variant to front")

    local rs_lat_cfg = eval_settings_case("rs", "latin", true)
    assert(rs_lat_cfg.input.kb_layout == "rs" and rs_lat_cfg.input.kb_options == "", "rs(latin) must not prepend us")

    local rs_uni_cfg = eval_settings_case("rs", "latinunicode", true)
    assert(rs_uni_cfg.input.kb_layout == "us,rs" and rs_uni_cfg.input.kb_options == "grp:alts_toggle", "rs(latinunicode) must prepend us + grp:alts_toggle")

    local ru_us_rus_cfg = eval_settings_case("ru,us", ",rus", true)
    assert(ru_us_rus_cfg.input.kb_layout == "us,ru,us" and ru_us_rus_cfg.input.kb_variant == ",,rus" and ru_us_rus_cfg.input.kb_options == "grp:alts_toggle", "ru,us(rus) must prepend plain us without moving non-Latin us(rus)")

    local us_ru_cfg = eval_settings_case("us,ru", "", true)
    assert(us_ru_cfg.input.kb_layout == "us,ru" and us_ru_cfg.input.kb_options == "grp:alts_toggle", "us,ru must keep us leading and add grp:alts_toggle")

    local has_selection_no_anim = false
    local has_shell_blur = false
    local has_cc_blur = false
    local has_toasts_blur = false
    local has_osd_blur = false
    local required_shell_namespaces = {
      ["nixos-media-controls"] = false,
      ["nixos-wifi"] = false,
      ["nixos-bluetooth"] = false,
      ["nixos-brightness"] = false,
      ["nixos-audio"] = false,
      ["nixos-power"] = false,
      ["nixos-clock"] = false,
      ["nixos-todo"] = false,
      ["nixos-launcher"] = false,
      ["nixos-wallpaper"] = false,
      ["nixos-overview"] = false,
      ["nixos-keybinds"] = false,
      ["nixos-session"] = false,
      ["nixos-weather"] = false,
      ["nixos-hotspot"] = false,
      ["nixos-updates"] = false,
      ["nixos-reload-popup"] = false,
      ["nixos-tooltip"] = false,
      ["nixos-osk"] = false,
    }
    for _, r in ipairs(state.layer_rules) do
      if r.no_anim == true then has_selection_no_anim = true end
      if r.blur == true and r.ignore_alpha ~= nil then
        has_shell_blur = true
        local ns = r.match and tostring(r.match.namespace or "") or ""
        if ns:find("nixos%-control%-center", 1) then has_cc_blur = true end
        if ns:find("nixos%-toasts", 1) then has_toasts_blur = true end
        if ns:find("nixos%-osd", 1) then has_osd_blur = true end
        for req_ns, _ in pairs(required_shell_namespaces) do
          if ns:find(req_ns, 1, true) then
            required_shell_namespaces[req_ns] = true
          end
        end
      end
    end
    assert(has_selection_no_anim, "Missing selection no_anim layer rule")
    if NIXOS_HYPR.transparencyEnabled then
      assert(has_shell_blur, "Missing Desktop Shell blur + ignore_alpha layer rule")
      assert(has_cc_blur, "Missing nixos-control-center blur + ignore_alpha layer rule")
      assert(has_toasts_blur, "Missing nixos-toasts blur + ignore_alpha layer rule")
      assert(has_osd_blur, "Missing nixos-osd blur + ignore_alpha layer rule")
      for ns, ok in pairs(required_shell_namespaces) do
        assert(ok, "Missing explicit blur + ignore_alpha layer rule for namespace: " .. ns)
      end
    else
      assert(not has_shell_blur, "Desktop Shell blur layer rules must be skipped when transparencyEnabled is false")
    end
  '';
in
  pkgs.runCommand "hyprland-lua" {
    nativeBuildInputs = [
      pkgs.lua
      pkgs.python3
      pkgsWithOverlay.nixos-theme
    ];
  } ''
    set -euo pipefail

    test -f ${vmHyprTree}/hypr/hyprland.lua
    test -f ${physicalHyprTree}/hypr/hyprland.lua
    test -f ${nvidiaHyprTree}/hypr/hyprland.lua
    test -f ${hybridHyprTree}/hypr/hyprland.lua

    # 1. Syntax-check every generated Lua file with luac -p
    find ${vmHyprTree}/hypr -name '*.lua' -exec luac -p {} +
    find ${physicalHyprTree}/hypr -name '*.lua' -exec luac -p {} +
    find ${nvidiaHyprTree}/hypr -name '*.lua' -exec luac -p {} +
    find ${hybridHyprTree}/hypr -name '*.lua' -exec luac -p {} +

    # 2. Stub load test when generated/hyprland-colors.lua is ABSENT (fallback colors)
    export XDG_STATE_HOME="$TMPDIR/state-absent"
    mkdir -p "$XDG_STATE_HOME"
    RULES_DUMP_PATH="$TMPDIR/rules-dump.tsv" lua ${luaHarness} ${vmHyprTree} vm absent
    lua ${luaHarness} ${physicalHyprTree} physical absent
    lua ${luaHarness} ${nvidiaHyprTree} nvidia absent
    lua ${luaHarness} ${hybridHyprTree} hybrid absent

    # 2b. Verify regex regression cases with Python re.search (matching Hyprland RE2/PCRE semantics)
    python3 - "$TMPDIR/rules-dump.tsv" <<'PYEOF'
    import re, sys
    rules = {}
    with open(sys.argv[1], encoding="utf-8") as fh:
      for line in fh:
        name, cls, title, init = line.rstrip("\n").split("\t")
        rules[name] = (cls, title, init)

    steam_re = re.compile(rules["steam-games"][0])
    assert steam_re.search("steam_app_440"), "steam-games must match steam_app_440"
    assert steam_re.search("gamescope"), "steam-games must match gamescope"
    assert not steam_re.search("steam_app440"), "steam-games must not match steam_app440"

    ff_re = re.compile(rules["firefox-browser-tag"][0])
    for ok in ("firefox", "org.mozilla.firefox", "zen", "zen-beta", "zen-alpha", "zen-browser", "librewolf"):
      assert ff_re.search(ok), f"firefox-browser-tag must match {ok}"
    for bad in ("zenith", "citizen-app", "my-zen-note"):
      assert not ff_re.search(bad), f"firefox-browser-tag must not match {bad}"

    share_re = re.compile(rules["browser-sharing-indicator"][1])
    assert share_re.search("meet.google.com is sharing your screen.")
    assert share_re.search("zoom.us is sharing a window.")
    assert share_re.search("discord.com is sharing a tab")
    assert not share_re.search("Alice is sharing notes - Element")

    dlg_re = re.compile(rules["file-dialogs"][2])
    for ok in ("Open", "Open File", "Open Files", "Open Folder", "Save", "Save As", "Choose File", "All Files", "File Upload"):
      assert dlg_re.search(ok), f"file-dialogs must match {ok}"
    for bad in ("OpenCode", "Saved Games", "OpenAPI Docs"):
      assert not dlg_re.search(bad), f"file-dialogs must not match {bad}"

    assert re.compile(rules["polkit-agent"][0]).search("hyprpolkitagent")
    assert re.compile(rules["webcam-overlay"][1]).search("WebcamOverlay")
    PYEOF

    # 2c. Verify nixos-reload-shell protects qylock, uses clean `hyprctl reload` (no duplicate binds), and logs stderr
    reload_bin=${lib.escapeShellArg "${vmReloadShell}/bin/nixos-reload-shell"}
    grep -q 'lock_shell\.qml' "$reload_bin"
    grep -q 'hyprctl reload' "$reload_bin"
    ! grep -q 'hyprctl eval' "$reload_bin"
    grep -q 'dbus-update-activation-environment --systemd' "$reload_bin"
    grep -q 'warp-cli --no-ansi --listen status' "$reload_bin"
    grep -q 'nixos-shell.log' "$reload_bin"

    # 3. Stub load test when generated/hyprland-colors.lua is PRESENT (via nixos-theme)
    export XDG_STATE_HOME="$TMPDIR/state-present"
    mkdir -p "$XDG_STATE_HOME"
    nixos-theme ${lib.escapeShellArg "${wallpaper}"} dark tonal-spot
    luac -p "$XDG_STATE_HOME/nixos/generated/hyprland-colors.lua"
    lua ${luaHarness} ${vmHyprTree} vm present
    lua ${luaHarness} ${physicalHyprTree} physical present
    lua ${luaHarness} ${nvidiaHyprTree} nvidia present
    lua ${luaHarness} ${hybridHyprTree} hybrid present

    touch $out
  ''
