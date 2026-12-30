{nixvim, ...}: {
  nixvim.plugins.lualine = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.lualine.enable = true;
  };
}
