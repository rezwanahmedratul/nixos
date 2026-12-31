{...}: {
  programs.yazi = {
    enable = true;
    enableZshIntegration = true;
    shellWrapperName = "yy";
    settings = {
      mgr = {
        ratio = [1 3 4];
        sort_by = "natural";
        sort_dir_first = true;
        show_hidden = false;
        show_symlink = true;
        linemode = "size";
        scrolloff = 5;
      };
      preview = {
        wrap = "no";
        tab_size = 2;
        max_width = 1200;
        max_height = 1200;
      };
    };
    keymap = {
      mgr.prepend_keymap = [
        {
          on = ["H"];
          run = "hidden toggle";
          desc = "Toggle hidden files";
        }
      ];
    };
  };
}
