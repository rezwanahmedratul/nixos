{...}: {
  programs.nixvim.plugins = {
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
      settings = {
        direction = "float";
        float_opts.border = "rounded";
      };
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
        completion = {
          menu.border = "rounded";
          documentation = {
            auto_show = true;
            auto_show_delay_ms = 500;
            window.border = "rounded";
          };
        };
        sources.default = ["lsp" "path" "snippets" "buffer"];
        snippets.preset = "luasnip";
        fuzzy.implementation = "prefer_rust_with_warning";
        signature = {
          enabled = true;
          window.border = "rounded";
        };
      };
    };

    luasnip.enable = true;
    friendly-snippets.enable = true;
  };
}
