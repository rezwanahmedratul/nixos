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
      window_rules = {},
      layer_rules = {},
      gestures = {},
      curves = {},
      animations = {},
      events = {},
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

    local function make_dsp(name)
      return setmetatable({}, {
        __index = function(_, k)
          return make_dsp(name .. "." .. k)
        end,
        __call = function(_, ...)
          return { dispatcher = name, args = { ... } }
        end,
      })
    end

    local exec_cmds = {}
    local dispatched = {}
    _G.hl = {
      config = function(tbl)
        assert(type(tbl) == "table", "hl.config expects a table")
        deep_merge(state.config, tbl)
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
        table.insert(state.binds, { keys = keys, action = action, opts = opts or {} })
        return {
          unbind = function() end,
          set_enabled = function() end,
        }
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
    assert(state.config.general and state.config.general.gaps_in == 4, "general.gaps_in must be 4")
    assert(state.config.general.gaps_out == 4, "general.gaps_out must be 4")
    assert(state.config.general.border_size == 0, "general.border_size must be 0")
    assert(state.config.general.layout == "dwindle", "general.layout must be dwindle")
    assert(state.config.decoration and state.config.decoration.rounding == 12, "decoration.rounding must be 12")
    assert(state.config.decoration.rounding_power == 2.5, "decoration.rounding_power must be 2.5")
    assert(state.config.decoration.active_opacity == 1.0, "decoration.active_opacity must be 1.0")
    assert(state.config.decoration.inactive_opacity == 1.0, "decoration.inactive_opacity must be 1.0")
    assert(state.config.input and state.config.input.kb_options == "", "input.kb_options must be empty string")
    assert(state.config.input.kb_layout == "us", "input.kb_layout must be us")
    assert(state.config.input.repeat_delay == 300, "input.repeat_delay must be 300")
    assert(state.config.input.repeat_rate == 50, "input.repeat_rate must be 50")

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
    assert_curve("stall", 1.0, -0.1, 0.7, 0.85)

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
    assert_anim("windowsMove", 3.0, "expressiveDefaultSpatial", "slide")
    assert_anim("layersIn", 2.7, "m3EmphasizedDecel", "popin 93%")
    assert_anim("layersOut", 2.4, "menu_accel", "popin 94%")
    assert_anim("fadeLayersIn", 0.5, "menu_decel")
    assert_anim("fadeLayersOut", 2.7, "stall")
    assert_anim("workspaces", 7.0, "menu_decel", "slide")
    assert_anim("specialWorkspace", 2.8, "m3EmphasizedDecel", "slidevert")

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
    assert(joined_exec:find("dbus%-update%-activation%-environment", 1), "startup hook must invoke dbus-update-activation-environment")
    assert(joined_exec:find("systemctl %-%-user import%-environment", 1), "startup hook must invoke systemctl --user import-environment")
    assert(joined_exec:find("cliphist", 1) and joined_exec:find("wl%-paste", 1), "startup hook must start wl-paste --watch cliphist store")
    assert(joined_exec:find("quickshell", 1), "startup hook must launch wrapped quickshell Desktop Shell")
    assert(joined_exec:find("NIXOS_POWER_BACKEND", 1), "startup hook must export NIXOS_POWER_BACKEND")
    assert(joined_exec:find("WAYLAND_DISPLAY", 1) and joined_exec:find("nixos%-hypr%-start", 1), "startup hook must include socket readiness and session marker guard")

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
      assert(b.xray == true, "blur.xray must be true")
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
      assert(state.config.decoration.shadow.range == 12, "shadow.range must be 12")
      assert(state.config.decoration.shadow.render_power == 3, "shadow.render_power must be 3")
      assert(state.config.input.touchpad and state.config.input.touchpad.natural_scroll == true, "touchpad.natural_scroll must be true")
      assert(state.config.input.touchpad.tap_to_click == true, "touchpad.tap_to_click must be true")
      assert(state.config.input.touchpad.disable_while_typing == true, "touchpad.disable_while_typing must be true")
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
    elseif expect_profile == "hybrid" then
      assert_ii_blur("hybrid")
      assert(state.config.cursor and state.config.cursor.no_hardware_cursors == 2, "hybrid must set cursor.no_hardware_cursors = 2")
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
      "CTRL+SUPER+W", "CTRL+SUPER+I", "CTRL+SUPER+K",
      "CAPS_LOCK",
      "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME", "XF86AUDIOMUTE",
      "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN",
      "XF86AUDIOPLAY", "XF86AUDIOPAUSE", "XF86AUDIONEXT", "XF86AUDIOPREV",
    }
    for _, req in ipairs(required) do
      assert(seen_binds[req], "Missing required keybinding: " .. req)
    end

    -- Verify locked / repeating hardware keys and OSD triggers
    local hardware_checks = {}
    local bind_cmds = {}
    for _, b in ipairs(state.binds) do
      local chord = normalize_chord(b.keys)
      hardware_checks[chord] = b.opts
      if type(b.action) == "table" and b.action.dispatcher == "hl.dsp.exec_cmd" then
        bind_cmds[chord] = tostring(b.action.args[1] or "")
      end
    end
    for _, k in ipairs({ "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME", "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN" }) do
      assert(hardware_checks[k].locked == true and hardware_checks[k].repeating == true, k .. " must be locked and repeating")
    end
    for _, k in ipairs({ "XF86AUDIOMUTE", "XF86AUDIOPLAY", "XF86AUDIOPAUSE", "XF86AUDIONEXT", "XF86AUDIOPREV" }) do
      assert(hardware_checks[k].locked == true, k .. " must be locked")
    end
    assert(hardware_checks["CAPS_LOCK"].locked == true and hardware_checks["CAPS_LOCK"].release == true and hardware_checks["CAPS_LOCK"].non_consuming == true, "CAPS_LOCK must be locked, release, and non_consuming")
    assert(bind_cmds["CAPS_LOCK"]:find("osd showCapsLock", 1, true), "CAPS_LOCK must trigger osd showCapsLock")
    for _, k in ipairs({ "XF86AUDIORAISEVOLUME", "XF86AUDIOLOWERVOLUME", "XF86AUDIOMUTE" }) do
      assert(bind_cmds[k]:find("osd showVolume", 1, true), k .. " must trigger osd showVolume")
    end
    for _, k in ipairs({ "XF86MONBRIGHTNESSUP", "XF86MONBRIGHTNESSDOWN" }) do
      assert(bind_cmds[k]:find("osd showBrightness", 1, true), k .. " must trigger osd showBrightness")
    end
    assert(not seen_binds["SUPER+COMMA"], "Dead SUPER+COMMA settings toggle bind must be removed")
    assert(bind_cmds["CTRL+SUPER+R"] == "qs ipc call capture record", "CTRL+SUPER+R must invoke capture record IPC, got: " .. tostring(bind_cmds["CTRL+SUPER+R"]))
    assert(bind_cmds["SUPER+ESCAPE"]:find("session toggle", 1, true), "SUPER+ESCAPE must invoke session toggle, got: " .. tostring(bind_cmds["SUPER+ESCAPE"]))
    assert(not bind_cmds["SUPER+ESCAPE"]:find("launcher power", 1, true), "SUPER+ESCAPE must not invoke launcher power")

    -- Verify window & layer rules
    local has_idle_inhibit = false
    local has_no_screen_share = false
    for _, r in ipairs(state.window_rules) do
      if r.idle_inhibit == "fullscreen" then has_idle_inhibit = true end
      if r.no_screen_share == true then has_no_screen_share = true end
      assert(r.name ~= "desktop-settings", "Dead desktop-settings window rule must be removed")
    end
    assert(has_idle_inhibit, "Missing idle_inhibit = 'fullscreen' window rule")
    assert(has_no_screen_share, "Missing no_screen_share window rule")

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
    assert(has_shell_blur, "Missing Desktop Shell blur + ignore_alpha layer rule")
    assert(has_cc_blur, "Missing nixos-control-center blur + ignore_alpha layer rule")
    assert(has_toasts_blur, "Missing nixos-toasts blur + ignore_alpha layer rule")
    assert(has_osd_blur, "Missing nixos-osd blur + ignore_alpha layer rule")
    for ns, ok in pairs(required_shell_namespaces) do
      assert(ok, "Missing explicit blur + ignore_alpha layer rule for namespace: " .. ns)
    end
  '';
in
  pkgs.runCommand "hyprland-lua" {
    nativeBuildInputs = [
      pkgs.lua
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
    lua ${luaHarness} ${vmHyprTree} vm absent
    lua ${luaHarness} ${physicalHyprTree} physical absent
    lua ${luaHarness} ${nvidiaHyprTree} nvidia absent
    lua ${luaHarness} ${hybridHyprTree} hybrid absent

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
