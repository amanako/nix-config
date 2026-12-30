{nixvim, ...}: {
  nixvim.plugins.mini = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.mini = {
      enable = true;
      mockDevIcons = true;

      modules = {
        icons.enable = true;
        pairs.enable = true;
        cmdline.enable = true;
      };
    };
  };
}
