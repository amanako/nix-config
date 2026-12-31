{nixvim, ...}: {
  nixvim.clipboard = {
    description = "Yank to and paste from the system clipboard.";

    includes = [nixvim.entry];

    hm.programs.nixvim = {
      clipboard.providers.wl-copy.enable = true;
      opts.clipboard = "unnamedplus";
    };
  };
}
