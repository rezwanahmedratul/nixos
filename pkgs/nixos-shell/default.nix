{
  lib,
  stdenv,
  lua,
  keybindsLua ? ../../modules/home/hyprland/lua/keybinds.lua,
}:
stdenv.mkDerivation {
  pname = "nixos-shell";
  version = "0.1.0";

  src = lib.cleanSource ./src;

  nativeBuildInputs = [lua];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    shellDir="$out/share/nixos/shell"
    mkdir -p "$shellDir"
    cp -r ./. "$shellDir/"

    # Generate KeybindsFallback.js directly from modules/home/hyprland/lua/keybinds.lua
    lua - ${lib.escapeShellArg keybindsLua} > "$shellDir/modules/KeybindsFallback.js" <<'LUAEOF'
      local keybinds_path = arg[1]
      local entries = {}
      local seen = {}

      local function js_escape(s)
        s = tostring(s or "")
        s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r")
        return s
      end

      local function make_dsp()
        local t = {}
        setmetatable(t, {
          __index = function() return make_dsp() end,
          __call = function() return {} end,
        })
        return t
      end

      _G.NIXOS_HYPR = { terminal = "alacritty" }
      _G.hl = {
        dsp = make_dsp(),
        bind = function(keys, _, opts)
          local desc = (type(opts) == "table" and opts.description) or ""
          local chord = tostring(keys or "")
          if chord ~= "" and desc ~= "" then
            local k = chord .. "\0" .. desc
            if not seen[k] then
              seen[k] = true
              table.insert(entries, { chord = chord, desc = desc })
            end
          end
        end,
      }

      assert(loadfile(keybinds_path))()

      io.write(".pragma library\n")
      io.write("var bindings = [\n")
      for i, e in ipairs(entries) do
        local comma = (i < #entries) and "," or ""
        io.write('  { chord: "' .. js_escape(e.chord) .. '", desc: "' .. js_escape(e.desc) .. '" }' .. comma .. "\n")
      end
      io.write("]\n")
    LUAEOF

    runHook postInstall
  '';

  meta = {
    description = "Custom repo-native Quickshell Desktop Shell for nixos";
    license = lib.licenses.mit;
    platforms = lib.platforms.linux;
  };
}
