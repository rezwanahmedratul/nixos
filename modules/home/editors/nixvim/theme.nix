{
  config,
  self,
  ...
}: let
  nixvimColorsFallback = self.lib.state.generatedPath config.xdg.stateHome "nixvim-colors.lua";
in {
  programs.nixvim.extraConfigLua = ''
    local function resolve_nixos_colors_path()
      local state_home = os.getenv("XDG_STATE_HOME")
      if state_home and state_home ~= "" then
        return state_home .. "/nixos-desktop/generated/nixvim-colors.lua"
      end
      local home = os.getenv("HOME")
      if home and home ~= "" then
        return home .. "/.local/state/nixos-desktop/generated/nixvim-colors.lua"
      end
      return ${builtins.toJSON nixvimColorsFallback}
    end

    local function load_nixos_colors()
      local ok, palette = pcall(dofile, resolve_nixos_colors_path())
      if ok and type(palette) == "table" then
        local ok_notify, notify = pcall(require, "notify")
        if ok_notify and palette.surface_container then
          notify.setup({ background_colour = palette.surface_container })
          vim.notify = notify
        end
        pcall(vim.api.nvim_exec_autocmds, "ColorScheme", { modeline = false })
      else
        vim.o.background = "dark"
        local ok_notify, notify = pcall(require, "notify")
        if ok_notify then
          notify.setup({ background_colour = "#000000" })
          vim.notify = notify
        end
      end
    end

    load_nixos_colors()

    vim.api.nvim_create_autocmd("Signal", {
      pattern = "SIGUSR1",
      callback = function()
        vim.schedule(load_nixos_colors)
      end,
    })
  '';
}
