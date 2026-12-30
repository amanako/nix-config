{nixvim, ...}: {
  nixvim.plugins.undotree = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.undotree = {
      enable = true;
    };
  };
}
