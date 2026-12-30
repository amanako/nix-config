{nixvim, ...}: {
  nixvim.plugins.yazi = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.yazi.enable = true;
  };
}
