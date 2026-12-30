{nixvim, ...}: {
  nixvim.extras = {
    includes = [nixvim.entry];

    hm.programs.nixvim.clipboard.providers.wl-copy.enable = true;
  };
}
