{nixvim, ...}: {
  nixvim.plugins.luasnip = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.luasnip = {
      enable = true;
    };
  };
}
