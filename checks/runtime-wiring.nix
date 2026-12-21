{
  lib,
  pkgs,
  pkgsWithOverlay,
  self,
  vmCfg,
}: let
  hmUser = vmCfg.home-manager.users.${vmCfg.nixos.user};
  hmBarTransparent =
    (self.nixosConfigurations.vm.extendModules {
      modules = [
        {
          nixos.shell.bar.transparent = true;
        }
      ];
    }).config.home-manager.users.${
      vmCfg.nixos.user
    };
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
  assert lib.assertMsg (!vmCfg.nixos.shell.bar.transparent) "nixos.shell.bar.transparent must default to false";
  assert lib.assertMsg (hmUser.home.sessionVariables.NIXOS_BAR_TRANSPARENT == "0") "NIXOS_BAR_TRANSPARENT must default to 0";
  assert lib.assertMsg (hmBarTransparent.home.sessionVariables.NIXOS_BAR_TRANSPARENT == "1") "NIXOS_BAR_TRANSPARENT must be 1 when nixos.shell.bar.transparent = true";
    pkgs.runCommand "runtime-wiring" {
      nativeBuildInputs = [
        pkgsWithOverlay.nixos-theme
        pkgs.lua
        pkgs.python3
        pkgs.gnugrep
      ];
    } ''
      set -euo pipefail

      # 1. Validate generated HM config files point to Runtime Layer targets (never /nix/store palettes)
      alacritty_toml=${lib.escapeShellArg "${hmUser.xdg.configFile."alacritty/alacritty.toml".source}"}
      python3 -c '
        import sys, tomllib
        d = tomllib.load(open(sys.argv[1], "rb"))
        imports = d["general"]["import"]
        assert any(p.endswith("/nixos-desktop/generated/alacritty.toml") and not p.startswith("/nix/store") for p in imports), imports
      ' "$alacritty_toml"

      kitty_conf=${pkgs.writeText "kitty.conf" hmAllTerminals.xdg.configFile."kitty/kitty.conf".text}
      grep -qE '^allow_remote_control socket-only$' "$kitty_conf"
      grep -qE '^include /home/ratul/\.local/state/nixos-desktop/generated/kitty\.conf$' "$kitty_conf"

      ghostty_cfg=${lib.escapeShellArg "${hmAllTerminals.xdg.configFile."ghostty/config".source}"}
      grep -qE '^config-file = \?/home/ratul/\.local/state/nixos-desktop/generated/ghostty$' "$ghostty_cfg"

      tmux_conf=${pkgs.writeText "tmux.conf" hmUser.xdg.configFile."tmux/tmux.conf".text}
      grep -qF 'source-file -q "/home/ratul/.local/state/nixos-desktop/generated/tmux-colors.conf"' "$tmux_conf"

      gtk3_css=${pkgs.writeText "gtk3.css" hmUser.xdg.configFile."gtk-3.0/gtk.css".text}
      grep -qF '@import url("file:///home/ratul/.local/state/nixos-desktop/generated/gtk3-colors.css");' "$gtk3_css"

      gtk4_css=${pkgs.writeText "gtk4.css" hmUser.xdg.configFile."gtk-4.0/gtk.css".text}
      grep -qF '@import url("file:///home/ratul/.local/state/nixos-desktop/generated/gtk4-colors.css");' "$gtk4_css"

      qt6ct_conf=${lib.escapeShellArg "${hmUser.xdg.configFile."qt6ct/qt6ct.conf".source}"}
      python3 -c '
        import configparser, sys
        cp = configparser.ConfigParser()
        cp.read(sys.argv[1])
        assert cp["Appearance"]["custom_palette"] == "true"
        assert cp["Appearance"]["color_scheme_path"] == "/home/ratul/.local/state/nixos-desktop/generated/qt6ct-colors.conf"
      ' "$qt6ct_conf"

      zen_chrome=${pkgs.writeText "userChrome.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userChrome.css".text}
      zen_content=${pkgs.writeText "userContent.css" hmUser.home.file."${hmUser.xdg.configHome}/zen/default/chrome/userContent.css".text}
      grep -qF '@import url("file:///home/ratul/.local/state/nixos-desktop/generated/zen-colors.css");' "$zen_chrome"
      grep -qF '@import url("file:///home/ratul/.local/state/nixos-desktop/generated/zen-colors.css");' "$zen_content"

      # 2. Validate nixvim Lua syntax, missing-file fallback, and SIGUSR1 live reload against matugen output
      nixvim_lua=${pkgs.writeText "nixvim-extra.lua" hmUser.programs.nixvim.extraConfigLua}
      luac -p "$nixvim_lua"

      export HOME="$TMPDIR/home"
      export XDG_STATE_HOME="$TMPDIR/state"
      mkdir -p "$HOME" "$XDG_STATE_HOME"

      lua - "$nixvim_lua" "$XDG_STATE_HOME" ${lib.escapeShellArg "${pkgsWithOverlay.nixos-theme}/bin/nixos-theme"} ${lib.escapeShellArg "${../assets/wallpapers/tree.png}"} <<'EOF'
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

      touch $out
    ''
