{nixvim, ...}: {
  nixvim.plugins.bufferline = {
    includes = [nixvim.entry];

    hm.programs.nixvim.plugins.bufferline = {
      enable = true;
      settings.options = {
        diagnostics = "nvim_lsp";
        mode = "buffers";
        close_icon = " ";
        buffer_close_icon = "󰅙 ";
        modified_icon = "󰔯 ";
      };
    };
  };
}
