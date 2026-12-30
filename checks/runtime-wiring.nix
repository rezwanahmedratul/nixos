{
  lib,
  pkgs,
  pkgsWithOverlay,
  self,
  vmCfg,
}: let
  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
  hmAllTerminals =
    (self.nixosConfigurations.vm.extendModules {
      modules = [
        {
          nixos.terminal = {
            kitty.enable = true;
            ghostty.enable = true;
          };
        }
      ];
    }).config.home-manager.users.${
      vmCfg.nixos.user
    };
in
  pkgs.runCommand "runtime-wiring" {
    nativeBuildInputs = [
      pkgsWithOverlay.nixos-theme
      pkgs.lua
      pkgs.python3
      pkgs.gnugrep
      pkgs.nodejs
    ];
  } ''
    set -euo pipefail

    # 1. Validate generated HM config files point to Runtime Layer targets (never /nix/store palettes)
    alacritty_toml=${lib.escapeShellArg "${hmUser.xdg.configFile."alacritty/alacritty.toml".source}"}
    python3 -c '
      import sys, tomllib
      d = tomllib.load(open(sys.argv[1], "rb"))
      imports = d["general"]["import"]
      assert any(p.endswith("/nixos/generated/alacritty.toml") and not p.startswith("/nix/store") for p in imports), imports
    ' "$alacritty_toml"

    kitty_conf=${pkgs.writeText "kitty.conf" hmAllTerminals.xdg.configFile."kitty/kitty.conf".text}
    grep -qE '^allow_remote_control socket-only$' "$kitty_conf"
    grep -qE '^include /home/ratul/\.local/state/nixos/generated/kitty\.conf$' "$kitty_conf"

    ghostty_cfg=${lib.escapeShellArg "${hmAllTerminals.xdg.configFile."ghostty/config".source}"}
    grep -qE '^config-file = \?/home/ratul/\.local/state/nixos/generated/ghostty$' "$ghostty_cfg"

    tmux_conf=${pkgs.writeText "tmux.conf" hmUser.xdg.configFile."tmux/tmux.conf".text}
    grep -qF 'source-file -q "/home/ratul/.local/state/nixos/generated/tmux-colors.conf"' "$tmux_conf"

    gtk3_css=${pkgs.writeText "gtk3.css" hmUser.xdg.configFile."gtk-3.0/gtk.css".text}
    grep -qF '@import url("file:///home/ratul/.local/state/nixos/generated/gtk3-colors.css");' "$gtk3_css"

    gtk4_css=${pkgs.writeText "gtk4.css" hmUser.xdg.configFile."gtk-4.0/gtk.css".text}
    grep -qF '@import url("file:///home/ratul/.local/state/nixos/generated/gtk4-colors.css");' "$gtk4_css"

    qt6ct_conf=${lib.escapeShellArg "${hmUser.xdg.configFile."qt6ct/qt6ct.conf".source}"}
    python3 -c '
      import configparser, sys
      cp = configparser.ConfigParser()
      cp.read(sys.argv[1])
      assert cp["Appearance"]["custom_palette"] == "true"
      assert cp["Appearance"]["color_scheme_path"] == "/home/ratul/.local/state/nixos/generated/qt6ct-colors.conf"
    ' "$qt6ct_conf"

    zen_chrome=${pkgs.writeText "userChrome.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userChrome.css".text}
    zen_content=${pkgs.writeText "userContent.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userContent.css".text}
    grep -qF '@import url("file:///home/ratul/.local/state/nixos/generated/zen-colors.css");' "$zen_chrome"
    grep -qF '@import url("file:///home/ratul/.local/state/nixos/generated/zen-colors.css");' "$zen_content"

    # 2. Validate nixvim Lua syntax, missing-file fallback, and SIGUSR1 live reload against matugen output
    nixvim_lua=${pkgs.writeText "nixvim-extra.lua" hmUser.programs.nixvim.extraConfigLua}
    luac -p "$nixvim_lua"

    export HOME="$TMPDIR/home"
    export XDG_STATE_HOME="$TMPDIR/state"
    mkdir -p "$HOME" "$XDG_STATE_HOME"

    lua - "$nixvim_lua" "$XDG_STATE_HOME" ${lib.escapeShellArg "${pkgsWithOverlay.nixos-theme}/bin/nixos-theme"} ${lib.escapeShellArg "${../wallpaper/tree.png}"} <<'EOF'
      local nixvim_lua, state_home, nixos_theme, wp = arg[1], arg[2], arg[3], arg[4]
      local sigusr1_cb = nil
      local hl_calls = {}
      local notify_bg = nil

      local function make_stub_module()
        local t = {}
        setmetatable(t, {
          __index = function(self, k)
            local child = make_stub_module()
            rawset(self, k, child)
            return child
          end,
          __call = function() return t end,
        })
        return t
      end

      package.preload["notify"] = function()
        return {
          setup = function(opts)
            if opts and opts.background_colour ~= nil then
              notify_bg = opts.background_colour
            end
          end,
        }
      end

      table.insert(package.searchers, function(modname)
        return function()
          return make_stub_module()
        end
      end)

      _G.vim = {
        g = {},
        o = {},
        tbl_extend = function(_, a, _) return a end,
        diagnostic = { config = function() end },
        keymap = { set = function() end },
        lsp = {
          buf = {},
          handlers = {},
          protocol = { make_client_capabilities = function() return {} end },
          config = function() end,
          enable = function() end,
        },
        schedule = function(fn) fn() end,
        api = {
          nvim_create_augroup = function() return 1 end,
          nvim_set_hl = function(_, group, spec)
            hl_calls[group] = spec
          end,
          nvim_create_autocmd = function(event, opts)
            if event == "Signal" and opts and opts.pattern == "SIGUSR1" then
              sigusr1_cb = opts.callback
            end
          end,
          nvim_exec_autocmds = function() end,
        },
      }

      -- Case A: nixvim-colors.lua missing -> must not error and must fall back safely
      assert(loadfile(nixvim_lua))()
      assert(_G.vim.o.background == "dark", "expected safe dark fallback when generated file missing")
      assert(notify_bg == "#000000", "expected fallback notify background")
      assert(type(sigusr1_cb) == "function", "expected SIGUSR1 autocmd callback")

      -- Case B: generate light palette via nixos-theme and trigger SIGUSR1 live reload
      local rc = os.execute(string.format("%q %q light tonal-spot >/dev/null", nixos_theme, wp))
      assert(rc == true or rc == 0, "nixos-theme failed")
      hl_calls = {}
      sigusr1_cb()
      assert(_G.vim.o.background == "light", "expected light background after SIGUSR1 reload")
      assert(hl_calls["Normal"] and type(hl_calls["Normal"].bg) == "string", "expected Normal highlight group set")
      assert(notify_bg and notify_bg ~= "#000000", "expected notify background updated from palette")
    EOF

    # 3. Validate sleep stats hook, smart lid policy, software-render detector, and SleepStats.js integration
    sleep_stats_bin=${lib.escapeShellArg vmCfg.environment.etc."systemd/system-sleep/nixos-sleep-stats".source}
    smart_lid_cfg_bin=${
      let
        sc =
          (self.nixosConfigurations.vm.extendModules {
            modules = [{nixos.power.smartLid.enable = true;}];
          }).config;
        lidPkg = builtins.head (builtins.filter (p: (p.pname or p.name or "") == "nixos-lid-policy") sc.environment.systemPackages);
      in
        lib.escapeShellArg "${lidPkg}/bin/nixos-lid-policy"
    }
    sw_detect_bin="$(grep -o '/nix/store/[^"]*-nixos-detect-software-render/bin/nixos-detect-software-render' ${lib.escapeShellArg hmUser.xdg.configFile."hypr/nixos/vars.lua".source} | head -n 1)"
    test -x "$sw_detect_bin"

    fix="$TMPDIR/sysfs-fixture"
    mkdir -p "$fix/ps/BAT0" "$fix/ps/hidpp_battery_0" "$fix/ps/AC" "$fix/ps/USBPD" "$fix/run" "$fix/state" "$fix/suspend_stats" "$fix/cpuidle" "$fix/pmc" "$fix/drm/card0-eDP-1" "$fix/drm/card0-HDMI-A-1" "$fix/empty-drm"
    echo "[s2idle] deep" > "$fix/mem_sleep"

    # Case 3a: energy-based battery + normal Intel PMC S0ix + exclude scope=Device peripheral
    echo Battery > "$fix/ps/BAT0/type"
    echo 1 > "$fix/ps/BAT0/present"
    echo Discharging > "$fix/ps/BAT0/status"
    echo 40000000 > "$fix/ps/BAT0/energy_now"
    echo 50000000 > "$fix/ps/BAT0/energy_full"
    echo Battery > "$fix/ps/hidpp_battery_0/type"
    echo Device > "$fix/ps/hidpp_battery_0/scope"
    echo 9999999 > "$fix/ps/hidpp_battery_0/energy_now"
    echo 9999999 > "$fix/ps/hidpp_battery_0/energy_full"
    echo Mains > "$fix/ps/AC/type"
    echo 0 > "$fix/ps/AC/online"
    echo "100.00 100.00" > "$fix/uptime"
    echo 10000000 > "$fix/cpuidle/low_power_idle_system_residency_us"
    echo 10000000 > "$fix/pmc/slp_s0_residency_usec"

    NIXOS_POWER_SUPPLY_PATH="$fix/ps" \
    NIXOS_SLEEP_RUN_DIR="$fix/run" \
    NIXOS_SLEEP_STATE_DIR="$fix/state" \
    NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" \
    NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
    NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" \
    NIXOS_UPTIME_PATH="$fix/uptime" \
    NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" pre suspend

    # 1 hour sleep, 2 Wh drained (4%), 90% S0ix
    echo 38000000 > "$fix/ps/BAT0/energy_now"
    echo "3700.00 3700.00" > "$fix/uptime"
    echo 3250000000 > "$fix/cpuidle/low_power_idle_system_residency_us"
    echo 3250000000 > "$fix/pmc/slp_s0_residency_usec"
    echo 3240000000 > "$fix/suspend_stats/last_hw_sleep"

    NIXOS_POWER_SUPPLY_PATH="$fix/ps" \
    NIXOS_SLEEP_RUN_DIR="$fix/run" \
    NIXOS_SLEEP_STATE_DIR="$fix/state" \
    NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" \
    NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
    NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" \
    NIXOS_UPTIME_PATH="$fix/uptime" \
    NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" post suspend

    node - "$fix/state/last-sleep" ${lib.escapeShellArg "${self}/pkgs/nixos-shell/src/services/internal/SleepStats.js"} <<'NODEEOF'
      const assert = require("node:assert/strict")
      const fs = require("node:fs")
      const vm = require("node:vm")
      const src = fs.readFileSync(process.argv[3], "utf8").replace(/^\s*\.pragma\s+library\s*\n/, "")
      const ctx = {}
      vm.createContext(ctx)
      vm.runInContext(src, ctx)
      const rec = ctx.parseLastSleep(fs.readFileSync(process.argv[2], "utf8"))
      assert.equal(rec.mode, "s2idle")
      assert.equal(rec.durationS, 3600)
      assert.equal(rec.acPlugged, false)
      assert.equal(rec.deltaPct, 4)
      assert.equal(rec.deltaWh, 2)
      assert.equal(rec.s0ixPct, 90)
    NODEEOF

    # Case 3b: charge-based battery + 32-bit Intel PMC wraparound (>71.6m sleep) falls back to 64-bit LPI
    rm -f "$fix/ps/BAT0/energy_now" "$fix/ps/BAT0/energy_full" "$fix/suspend_stats/last_hw_sleep"
    echo 4000000 > "$fix/ps/BAT0/charge_now"
    echo 5000000 > "$fix/ps/BAT0/charge_full"
    echo 10000000 > "$fix/ps/BAT0/voltage_min_design"
    echo "100.00 100.00" > "$fix/uptime"
    echo 0 > "$fix/cpuidle/low_power_idle_system_residency_us"
    echo 0 > "$fix/pmc/slp_s0_residency_usec"
    NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_SLEEP_RUN_DIR="$fix/run" NIXOS_SLEEP_STATE_DIR="$fix/state" \
      NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
      NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" NIXOS_UPTIME_PATH="$fix/uptime" NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" pre suspend

    # 2h sleep (7200s = 7.2e9 us); PMC wraps mod 2^32 to ~2.9e9 us, LPI stays true at 7.0e9 us (97%)
    echo 3800000 > "$fix/ps/BAT0/charge_now"
    echo "7300.00 7300.00" > "$fix/uptime"
    echo 7000000000 > "$fix/cpuidle/low_power_idle_system_residency_us"
    echo 2705032704 > "$fix/pmc/slp_s0_residency_usec"
    NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_SLEEP_RUN_DIR="$fix/run" NIXOS_SLEEP_STATE_DIR="$fix/state" \
      NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
      NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" NIXOS_UPTIME_PATH="$fix/uptime" NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" post suspend
    grep -qF $'s0ix_pct\t97' "$fix/state/last-sleep"
    grep -qF $'delta_pct\t4.0' "$fix/state/last-sleep"

    # Case 3c: USB-PD online=2 detected as AC when battery is not discharging
    echo Full > "$fix/ps/BAT0/status"
    echo USB_PD > "$fix/ps/USBPD/type"
    echo 2 > "$fix/ps/USBPD/online"
    echo "10.00 10.00" > "$fix/uptime"
    NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_SLEEP_RUN_DIR="$fix/run" NIXOS_SLEEP_STATE_DIR="$fix/state" \
      NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
      NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" NIXOS_UPTIME_PATH="$fix/uptime" NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" pre suspend
    echo "610.00 610.00" > "$fix/uptime"
    NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_SLEEP_RUN_DIR="$fix/run" NIXOS_SLEEP_STATE_DIR="$fix/state" \
      NIXOS_SUSPEND_STATS_PATH="$fix/suspend_stats" NIXOS_CPUIDLE_PATH="$fix/cpuidle" \
      NIXOS_MEM_SLEEP_PATH="$fix/mem_sleep" NIXOS_UPTIME_PATH="$fix/uptime" NIXOS_PMC_DEBUG_PATH="$fix/pmc" \
      "$sleep_stats_bin" post suspend
    grep -qF $'ac_plugged\t1' "$fix/state/last-sleep"

    # Case 3d: smart lid policy decisions
    echo connected > "$fix/drm/card0-eDP-1/status"
    echo connected > "$fix/drm/card0-HDMI-A-1/status"
    echo 1 > "$fix/ps/AC/online"
    test "$(NIXOS_SKIP_HYPRCTL=1 NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_DRM_PATH="$fix/drm" "$smart_lid_cfg_bin" --decide)" = "awake"
    echo disconnected > "$fix/drm/card0-HDMI-A-1/status"
    test "$(NIXOS_SKIP_HYPRCTL=1 NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_DRM_PATH="$fix/drm" "$smart_lid_cfg_bin" --decide)" = "lock"
    echo 0 > "$fix/ps/AC/online"
    echo 0 > "$fix/ps/USBPD/online"
    echo Discharging > "$fix/ps/BAT0/status"
    test "$(NIXOS_SKIP_HYPRCTL=1 NIXOS_POWER_SUPPLY_PATH="$fix/ps" NIXOS_DRM_PATH="$fix/drm" "$smart_lid_cfg_bin" --decide)" = "suspend"

    # Case 3e: software-render detector
    NIXOS_GL_RENDERER="llvmpipe (LLVM 19.1.0, 256 bits)" "$sw_detect_bin"
    ! NIXOS_GL_RENDERER="Mesa Intel(R) Iris(R) Xe Graphics" "$sw_detect_bin"
    NIXOS_DRM_DEV_DIR="$fix/empty-drm" "$sw_detect_bin"

    # Case 4: T13 brightness/DDC helper, crash-watch JSON parser, and nixcli reminder JSON
    bright_bin="$(grep -o '/nix/store/[^"]*-nixos-brightness-display/bin/nixos-brightness-display' ${lib.escapeShellArg hmUser.xdg.configFile."hypr/nixos/vars.lua".source} | head -n 1)"
    test -x "$bright_bin"
    bl_fix="$TMPDIR/backlight-fix"
    mkdir -p "$bl_fix/bl/appletb_backlight" "$bl_fix/bl/intel_backlight" "$bl_fix/cache" "$bl_fix/i2c-empty" "$bl_fix/i2c" "$bl_fix/bin" "$bl_fix/rem"
    test "$(NIXOS_BACKLIGHT_PATH="$bl_fix/bl" "$bright_bin" --pick-backlight)" = "intel_backlight"
    rm -rf "$bl_fix/bl/intel_backlight"
    ! NIXOS_BACKLIGHT_PATH="$bl_fix/bl" "$bright_bin" --pick-backlight

    # Fake ddcutil + i2c device to test caching, adjustment, and graceful unavailable fallback
    touch "$bl_fix/i2c/i2c-7"
    ln -s ${pkgs.writeShellScript "fake-ddcutil" ''
      echo "$@" >> "$DDC_LOG"
      if [[ " $* " == *" detect "* ]]; then
        if [[ "''${DDC_MODE:-ok}" == "ok" ]]; then
          printf 'Display 1\n   I2C bus: /dev/i2c-7\n   DRM connector: card0-DP-1\n'
        fi
        exit 0
      fi
      if [[ " $* " == *" getvcp "* ]]; then
        printf 'VCP 10 C 40 100\n'
        exit 0
      fi
      if [[ " $* " == *" setvcp "* ]]; then
        exit 0
      fi
      exit 1
    ''} "$bl_fix/bin/ddcutil"

    # External display with DDC: detects bus, reads 40%, steps +5% -> 45%, caches bus
    : > "$bl_fix/ddc.log"
    out_pct="$(DDC_LOG="$bl_fix/ddc.log" NIXOS_DDCUTIL_BIN="$bl_fix/bin/ddcutil" NIXOS_I2C_DEV_DIR="$bl_fix/i2c" NIXOS_BRIGHTNESS_CACHE_DIR="$bl_fix/cache" "$bright_bin" --no-osd --monitor DP-1 +5%)"
    test "$out_pct" = "45"
    grep -q 'setvcp 10 45' "$bl_fix/ddc.log"
    grep -q -- '--skip-ddc-checks' "$bl_fix/ddc.log"
    grep -q -- '--noverify' "$bl_fix/ddc.log"
    # Second press within range TTL skips detect & getvcp
    : > "$bl_fix/ddc.log"
    out_pct2="$(DDC_LOG="$bl_fix/ddc.log" NIXOS_DDCUTIL_BIN="$bl_fix/bin/ddcutil" NIXOS_I2C_DEV_DIR="$bl_fix/i2c" NIXOS_BRIGHTNESS_CACHE_DIR="$bl_fix/cache" "$bright_bin" --no-osd --monitor DP-1 +5%)"
    test "$out_pct2" = "50"
    ! grep -q 'detect' "$bl_fix/ddc.log"
    grep -q 'setvcp 10 50' "$bl_fix/ddc.log"

    # Projector / monitor / VM without DDC fails gracefully and negative-caches
    : > "$bl_fix/ddc.log"
    ! DDC_LOG="$bl_fix/ddc.log" DDC_MODE=none NIXOS_DDCUTIL_BIN="$bl_fix/bin/ddcutil" NIXOS_I2C_DEV_DIR="$bl_fix/i2c" NIXOS_BRIGHTNESS_CACHE_DIR="$bl_fix/cache" "$bright_bin" --no-osd --monitor HDMI-A-9 +5% 2>"$bl_fix/err.log"
    test ! -s "$bl_fix/err.log"
    grep -q '^unavailable ' "$bl_fix/cache/HDMI-A-9.bus"
    : > "$bl_fix/ddc.log"
    ! DDC_LOG="$bl_fix/ddc.log" DDC_MODE=none NIXOS_DDCUTIL_BIN="$bl_fix/bin/ddcutil" NIXOS_I2C_DEV_DIR="$bl_fix/i2c" NIXOS_BRIGHTNESS_CACHE_DIR="$bl_fix/cache" "$bright_bin" --no-osd --monitor HDMI-A-9 +5%
    test ! -s "$bl_fix/ddc.log"

    # No /dev/i2c-* at all (VM): never calls ddcutil
    : > "$bl_fix/ddc.log"
    ! DDC_LOG="$bl_fix/ddc.log" NIXOS_DDCUTIL_BIN="$bl_fix/bin/ddcutil" NIXOS_I2C_DEV_DIR="$bl_fix/i2c-empty" NIXOS_BRIGHTNESS_CACHE_DIR="$bl_fix/cache" "$bright_bin" --no-osd --monitor DP-9 +5%
    test ! -s "$bl_fix/ddc.log"

    # Crash watcher JSON parsing & filtering (enable opt-in module for test coverage)
    crash_bin=${
      let
        cc =
          (self.nixosConfigurations.vm.extendModules {
            modules = [{nixos.services.crashWatch.enable = true;}];
          }).config;
        cHm = cc.home-manager.users.${cc.nixos.user};
      in
        lib.escapeShellArg "${builtins.head (builtins.filter (p: (p.pname or p.name or "") == "nixos-crash-watch") cHm.home.packages)}/bin/nixos-crash-watch"
    }
    test -x "$crash_bin"
    parsed="$(printf '%s\n' '{"_UID":"1000","COREDUMP_COMM":"trunc-name","COREDUMP_PID":"4242","COREDUMP_EXE":"/usr/bin/my-app","COREDUMP_SIGNAL_NAME":"SIGSEGV","COREDUMP_TIMESTAMP":"1766760000000000"}' | NIXOS_CRASH_UID=1000 "$crash_bin" --parse-json)"
    printf '%s\n' "$parsed" | grep -q $'^my-app\t4242\tSIGSEGV\t'
    # Different UID ignored
    ! printf '%s\n' '{"_UID":"999","COREDUMP_COMM":"foo","COREDUMP_PID":"1","COREDUMP_EXE":"/bin/foo"}' | NIXOS_CRASH_UID=1000 "$crash_bin" --parse-json
    # CMake try_run probe ignored
    ! printf '%s\n' '{"_UID":"1000","COREDUMP_COMM":"cmTC_123ab","COREDUMP_PID":"1","COREDUMP_EXE":"/tmp/CMakeFiles/CMakeScratch/TryCompile-x/cmTC_123ab"}' | NIXOS_CRASH_UID=1000 "$crash_bin" --parse-json
    # Self crash ignored
    ! printf '%s\n' '{"_UID":"1000","COREDUMP_COMM":"nixos-crash-watch","COREDUMP_PID":"1","COREDUMP_EXE":"/nix/store/x/bin/nixos-crash-watch"}' | NIXOS_CRASH_UID=1000 "$crash_bin" --parse-json
    # Hostile slashes in COREDUMP_COMM sanitized to basename
    sanitized="$(printf '%s\n' '{"_UID":"1000","COREDUMP_COMM":"../../evil","COREDUMP_PID":"77","COREDUMP_EXE":""}' | NIXOS_CRASH_UID=1000 "$crash_bin" --parse-json)"
    printf '%s\n' "$sanitized" | grep -q $'^evil\t77\t'

    # nixcli reminder JSON output & validation
    nixcli_bin=${lib.escapeShellArg "${builtins.head (builtins.filter (p: (p.pname or p.name or "") == "nixcli") hmUser.home.packages)}/bin/nixcli"}
    test -x "$nixcli_bin"
    printf 'Check oven' > "$bl_fix/rem/nixos-reminder-100-2.message"
    ln -s ${pkgs.writeShellScript "fake-systemctl" ''
            cat <<'JSON'
      [
        {"unit": "nixos-reminder-100-2.timer", "next": 1766760600000000},
        {"unit": "nixos-reminder-100-1.timer", "next": 1766760120000000},
        {"unit": "nixos-reminder-old.timer", "next": 1766759900000000},
        {"unit": "nixos-reminder-null.timer", "next": null}
      ]
      JSON
    ''} "$bl_fix/bin/systemctl"
    rem_json="$(NIXOS_SYSTEMCTL_BIN="$bl_fix/bin/systemctl" NIXOS_REMINDERS_DIR="$bl_fix/rem" NIXOS_REMINDERS_NOW=1766760000 "$nixcli_bin" reminder show --json)"
    node - "$rem_json" <<'NODEEOF'
      const assert = require("node:assert/strict")
      const d = JSON.parse(process.argv[2])
      assert.equal(d.active, true)
      assert.equal(d.count, 2)
      assert.equal(d.reminders[0].unit, "nixos-reminder-100-1")
      assert.equal(d.reminders[0].remainingSeconds, 120)
      assert.equal(d.reminders[1].unit, "nixos-reminder-100-2")
      assert.equal(d.reminders[1].message, "Check oven")
      assert.equal(d.reminders[1].remainingSeconds, 600)
    NODEEOF
    # Reject invalid durations
    ! "$nixcli_bin" reminder add 0m "nope" 2>/dev/null
    ! "$nixcli_bin" reminder add abc "nope" 2>/dev/null

    # 5. Hibernation setup script fails fast when chattr/lsattr are missing from PATH
    hib_script=${lib.escapeShellArg "${self}/scripts/setup-hibernation.sh"}
    hib_bin="$TMPDIR/hib-restricted-bin"
    mkdir -p "$hib_bin"
    hib_err="$TMPDIR/hib-err.log"
    if PATH="$hib_bin" ${pkgs.bash}/bin/bash "$hib_script" >/dev/null 2>"$hib_err"; then
      echo "expected setup-hibernation.sh to fail when chattr/lsattr are missing" >&2
      exit 1
    fi
    grep -qF 'chattr' "$hib_err"
    grep -qF 'lsattr' "$hib_err"
    grep -qF 'sudo nixos-setup-hibernation' "$hib_err"
    grep -qF 'nix shell nixpkgs#e2fsprogs -c sudo ./scripts/setup-hibernation.sh' "$hib_err"

    touch $out
  ''
