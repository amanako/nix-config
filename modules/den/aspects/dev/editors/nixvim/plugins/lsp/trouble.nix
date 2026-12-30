{nixvim, ...}: {
  nixvim.plugins.trouble = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.trouble = {
      enable = true;
      settings = {
        auto_close = true;
        auto_jump = true;
        auto_refresh = true;
        focus = true;
      };
    };
  };
}
