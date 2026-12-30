{nixvim, ...}: {
  nixvim.opts = {
    includes = [nixvim.entry];

    hm.programs.nixvim.opts = {
      # Numbers
      number = true;
      relativenumber = true;
      wrap = false;
      # cursorline = true;
      signcolumn = "yes";

      # Search
      ignorecase = true;
      smartcase = true;
      incsearch = true;
      # hlsearch = true;

      # Tab/Shift
      shiftwidth = 2;
      tabstop = 2;
      expandtab = true;

      # Swap
      swapfile = false;
      backup = false;
      writebackup = false;
      undofile = true;

      # Fold
      foldmethod = "indent";
      foldlevel = 99;
      foldenable = false;

      timeoutlen = 500;
      completeopt = "menuone,noselect";
      updatetime = 250;

      splitbelow = true;
      splitright = true;

      clipboard = "unnamedplus";
    };
  };
}
