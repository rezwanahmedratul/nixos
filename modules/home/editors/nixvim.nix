{
  config,
  inputs,
  pkgs,
  self,
  ...
}: let
  nixvimColorsFallback = self.lib.state.generatedPath config.xdg.stateHome "nixvim-colors.lua";
in {
  imports = [inputs.nixvim.homeModules.nixvim];

  programs.nixvim = {
    enable = true;
    nixpkgs.useGlobalPackages = true;
    viAlias = true;
    vimAlias = true;

    globals = {
      mapleader = " ";
      maplocalleader = " ";
    };

    opts = {
      number = true;
      relativenumber = false;
      shiftwidth = 2;
      tabstop = 2;
      expandtab = true;
      smartindent = true;
      wrap = false;
      swapfile = false;
      termguicolors = true;
      signcolumn = "yes";
      updatetime = 200;
      cursorline = true;
      spell = true;
      spelllang = ["en"];
      clipboard = "unnamedplus";
    };

    plugins = {
      web-devicons.enable = true;
      lualine = {
        enable = true;
        settings.options.theme = "auto";
      };
      bufferline.enable = true;
      indent-blankline.enable = true;
      colorizer.enable = true;
      illuminate.enable = true;
      neo-tree.enable = true;
      telescope.enable = true;
      treesitter.enable = true;
      notify.enable = true;
      alpha = {
        enable = true;
        theme = "dashboard";
      };
      gitsigns.enable = true;
      diffview.enable = true;
      vim-surround.enable = true;
      comment.enable = true;
      which-key.enable = true;
      nvim-autopairs = {
        enable = true;
        settings = {
          check_ts = true;
          enable_check_bracket_line = false;
        };
      };
      toggleterm = {
        enable = true;
        settings.direction = "float";
      };
      trouble.enable = true;

      blink-cmp = {
        enable = true;
        settings = {
          keymap = {
            preset = "default";
            "<CR>" = ["accept" "fallback"];
            "<Tab>" = ["select_next" "fallback"];
            "<S-Tab>" = ["select_prev" "fallback"];
          };
          appearance.nerd_font_variant = "mono";
          completion.documentation = {
            auto_show = true;
            auto_show_delay_ms = 500;
          };
          sources.default = ["lsp" "path" "snippets" "buffer"];
          snippets.preset = "luasnip";
          fuzzy.implementation = "prefer_rust_with_warning";
          signature.enabled = true;
        };
      };

      luasnip.enable = true;
      friendly-snippets.enable = true;
      lsp-signature.enable = true;

      lsp = {
        enable = true;
        servers = {
          nil_ls.enable = true;
          lua_ls.enable = true;
          pyright.enable = true;
          html.enable = true;
          cssls.enable = true;
          clangd.enable = true;
          rust_analyzer = {
            enable = true;
            installCargo = false;
            installRustc = false;
          };
          hyprls.enable = true;
        };
        keymaps.diagnostic = {
          "<leader>dl" = "open_float";
          "[d" = "goto_prev";
          "]d" = "goto_next";
        };
      };

      conform-nvim = {
        enable = true;
        settings = {
          formatters_by_ft = {
            nix = ["alejandra"];
            lua = ["stylua"];
            javascript = ["prettierd"];
            css = ["prettierd"];
            html = ["prettierd"];
            markdown = ["prettierd"];
            sh = ["shfmt"];
          };
          format_on_save.lsp_fallback = true;
        };
      };
    };

    keymaps = [
      {
        key = "jk";
        mode = ["i"];
        action = "<ESC>";
        options.desc = "Exit insert mode";
      }
      {
        key = "<leader>ff";
        mode = ["n"];
        action = "<cmd>Telescope find_files<cr>";
        options.desc = "Search files by name";
      }
      {
        key = "<leader>lg";
        mode = ["n"];
        action = "<cmd>Telescope live_grep<cr>";
        options.desc = "Search files by contents";
      }
      {
        key = "<leader>fe";
        mode = ["n"];
        action = "<cmd>Neotree toggle<cr>";
        options.desc = "File browser toggle";
      }
      {
        key = "<leader>t";
        mode = ["n"];
        action = "<cmd>ToggleTerm<CR>";
        options.desc = "Toggle terminal";
      }
      {
        key = "<leader>.";
        mode = ["n"];
        action = "<cmd>lua require('Comment.api').toggle.linewise.current()<CR>";
        options.desc = "Comment line";
      }
      {
        key = "<leader>.";
        mode = ["v"];
        action = "<esc><cmd>lua require('Comment.api').toggle.linewise(vim.fn.visualmode())<CR>";
        options.desc = "Comment selection";
      }
      {
        key = "<leader>dt";
        mode = ["n"];
        action = "<cmd>Trouble diagnostics toggle<cr>";
        options.desc = "Toggle diagnostics list";
      }
      {
        key = "<F1>";
        mode = ["n" "i" "v" "x" "s" "o" "t" "c"];
        action = "<Nop>";
        options.desc = "Disable accidental F1 help";
      }
    ];

    extraPackages = with pkgs; [
      alejandra
      clang-tools
      fd
      hyprls
      lazygit
      lua-language-server
      nil
      prettierd
      pyright
      ripgrep
      rust-analyzer
      shfmt
      stylua
      vscode-langservers-extracted
      wl-clipboard
    ];

    extraConfigLua = ''
      vim.diagnostic.config({
        virtual_text = { prefix = "●", spacing = 2 },
        update_in_insert = true,
        severity_sort = true,
        underline = true,
        signs = true,
      })

      if vim.g.__nixvim_lsp_attached ~= true then
        vim.g.__nixvim_lsp_attached = true
        vim.api.nvim_create_autocmd("LspAttach", {
          callback = function(args)
            local bufnr = args.buf
            local map = function(mode, lhs, rhs, desc)
              vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
            end
            map("n", "K", vim.lsp.buf.hover, "Hover docs")
            map("n", "gd", vim.lsp.buf.definition, "Goto definition")
            map("n", "gD", vim.lsp.buf.declaration, "Goto declaration")
            map("n", "gi", vim.lsp.buf.implementation, "Goto implementation")
            map("n", "gr", vim.lsp.buf.references, "References")
            map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
            map("n", "<leader>ca", vim.lsp.buf.code_action, "Code action")
          end,
        })
      end

      local function resolve_rice_colors_path()
        local state_home = os.getenv("XDG_STATE_HOME")
        if state_home and state_home ~= "" then
          return state_home .. "/nixos-rice/generated/nixvim-colors.lua"
        end
        local home = os.getenv("HOME")
        if home and home ~= "" then
          return home .. "/.local/state/nixos-rice/generated/nixvim-colors.lua"
        end
        return ${builtins.toJSON nixvimColorsFallback}
      end

      local function load_rice_colors()
        local ok, palette = pcall(dofile, resolve_rice_colors_path())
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

      load_rice_colors()

      vim.api.nvim_create_autocmd("Signal", {
        pattern = "SIGUSR1",
        callback = function()
          vim.schedule(load_rice_colors)
        end,
      })
    '';
  };
}
