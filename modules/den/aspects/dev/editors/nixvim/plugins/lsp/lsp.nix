{nixvim, ...}: {
  nixvim.plugins.lsp = {
    includes = [nixvim.entry];

    hm = {
      programs.nixvim = {
        plugins = {
          lspkind.enable = true;
          lsp-signature.enable = true;

          lsp = {
            enable = true;

            servers = {
              nixd.enable = true;
              clangd.enable = true;
              cmake.enable = true;
              html.enable = true;
              just.enable = true;
              bashls.enable = true;
            };

            keymaps = {
              silent = true;
              lspBuf = {
                "<leader>ca" = {
                  action = "code_action";
                  desc = "LSP code action";
                };
                "<leader>cr" = {
                  action = "rename";
                  desc = "LSP rename";
                };
              };
            };
          };
        };

        # Formatting is left to other tools for some servers, and large files skip
        # the expensive features.
        extraConfigLua = ''
          local function nixvim_on_attach(args)
            local client = vim.lsp.get_client_by_id(args.data.client_id)
            local bufnr = args.buf
            if not client then return end

            local ok, stats = pcall(vim.uv.fs_stat, vim.api.nvim_buf_get_name(bufnr))
            local is_large = ok and stats and stats.size and stats.size > 256 * 1024

            local disable_format = {
              tsserver = true,
              vtsls = true,
              eslint = true,
            }

            if disable_format[client.name] or is_large then
              client.server_capabilities.documentFormattingProvider = false
              client.server_capabilities.documentRangeFormattingProvider = false
            end

            if client.name == "vtsls" then
              client.server_capabilities.documentHighlightProvider = false
            end

            if is_large and client.server_capabilities.semanticTokensProvider then
              client.server_capabilities.semanticTokensProvider = nil
            end
          end

          vim.api.nvim_create_autocmd("LspAttach", {
            callback = nixvim_on_attach,
          })
        '';
      };
    };
  };
}
