{nixvim, ...}: {
  nixvim.plugins.which-key = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.which-key = {
      enable = true;
      settings = {
        delay = 200;
        expand = 1;
      };
    };
  };
}
