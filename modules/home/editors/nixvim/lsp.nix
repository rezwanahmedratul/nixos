{pkgs, ...}: {
  programs.nixvim = {
    plugins = {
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
            typescript = ["prettierd"];
            json = ["prettierd"];
            yaml = ["prettierd"];
            css = ["prettierd"];
            html = ["prettierd"];
            markdown = ["prettierd"];
            sh = ["shfmt"];
            c = ["clang-format"];
            cpp = ["clang-format"];
          };
          format_on_save.lsp_fallback = true;
        };
      };
    };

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
        update_in_insert = false,
        severity_sort = true,
        underline = true,
        signs = true,
        float = { border = "rounded" },
      })

      if vim.g.__nixvim_lsp_attached ~= true then
        vim.g.__nixvim_lsp_attached = true
        vim.api.nvim_create_autocmd("LspAttach", {
          callback = function(args)
            local bufnr = args.buf
            local map = function(mode, lhs, rhs, desc)
              vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
            end
            map("n", "K", function()
              vim.lsp.buf.hover({ border = "rounded" })
            end, "Hover docs")
            map("n", "gd", vim.lsp.buf.definition, "Goto definition")
            map("n", "gD", vim.lsp.buf.declaration, "Goto declaration")
            map("n", "gi", vim.lsp.buf.implementation, "Goto implementation")
            map("n", "gr", vim.lsp.buf.references, "References")
            map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
            map("n", "<leader>ca", vim.lsp.buf.code_action, "Code action")
          end,
        })
      end
    '';
  };
}
