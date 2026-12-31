{...}: {
  programs.nixvim = {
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
      undofile = true;
      ignorecase = true;
      smartcase = true;
      scrolloff = 8;
      splitbelow = true;
      splitright = true;
      timeoutlen = 300;
      laststatus = 3;
      termguicolors = true;
      signcolumn = "yes";
      updatetime = 200;
      cursorline = true;
      spell = false;
      spelllang = ["en"];
      clipboard = "unnamedplus";
    };

    autoCmd = [
      {
        event = ["FileType"];
        pattern = ["markdown" "gitcommit" "text" "typst"];
        command = "setlocal spell";
      }
    ];
  };
}
