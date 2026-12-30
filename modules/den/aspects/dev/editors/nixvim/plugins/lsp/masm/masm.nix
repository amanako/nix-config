{
  den,
  lib,
  nixvim,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  nixvim.plugins.masm = {
    description = "MASM (Microsoft Macro Assembler) highlighting, completions, hover docs and linting.";

    includes = [
      nixvim.entry
      (den.batteries.unfree ["uasm"])
    ];

    userSettings = {
      architecture = mkOption {
        type = types.enum ["x86" "x86-64"];
        default = "x86";
        example = "x86-64";
        description = ''
          Architecture to write programs for. Selects the documented instruction set and
          how files without a `.model` directive are assembled; files with one are never 64-bit.
        '';
      };

      fileExtensions = mkOption {
        type = types.listOf types.str;
        default = ["asm"];
        example = ["asm" "inc"];
        description = "File extensions to open as MASM, unless the file sets `asmsyntax=<filetype>` in its first five lines.";
      };

      includePaths = mkOption {
        type = types.listOf types.path;
        default = [];
        example = ["/home/user/irvine"];
        description = "Directories searched for `include` files, in addition to the directory of the source file.";
      };

      lintFlags = mkOption {
        type = types.listOf types.str;
        default = ["-Zne" "-nomlib"];
        example = ["-Zne" "-nomlib" "-W3"];
        description = "Additional UASM flags for linting. The default turns off UASM's own extensions and macros.";
      };
    };

    hm = {
      pkgs,
      user,
      ...
    }: let
      cfg = user.settings.nixvim.plugins.masm;
      is64bit = cfg.architecture == "x86-64";

      # asm-lsp reports every request on stderr, which Neovim logs as errors.
      quietAsmLsp = pkgs.writeShellScript "asm-lsp-quiet" ''
        exec ${lib.getExe pkgs.asm-lsp} "$@" \
          2> >(exec ${lib.getExe pkgs.gnugrep} --line-buffered -vE '^INFO |\$/cancelRequest' >&2)
      '';
    in {
      programs.nixvim = {
        # Neovim bundles the `masm` syntax, but by default only detects it from a few markers.
        filetype.extension = lib.genAttrs cfg.fileExtensions (_: {
          __raw = ''
            function(path, bufnr)
              return require("vim.filetype.detect").asm_syntax(path, bufnr) or "masm"
            end
          '';
        });

        plugins.lsp = {
          enable = true;
          servers.asm_lsp = {
            enable = true;
            cmd = ["${quietAsmLsp}"];
            filetypes = ["masm"];
            # asm-lsp answers with an error when it has no signature, which it rarely has.
            extraOptions.on_init.__raw = ''
              function(client)
                client.server_capabilities.signatureHelpProvider = nil
              end
            '';
          };
        };

        plugins.lint = {
          enable = true;
          lintersByFt.masm = ["uasm"];
          # nixvim's own package set does not have the unfree exception above.
          autoInstall.overrides.uasm = pkgs.uasm;
          customLinters.uasm = {
            cmd = lib.getExe pkgs.uasm;
            stdin = false;
            stream = "stderr";
            ignore_exitcode = true;
            args =
              ["-q" "-Zs"]
              ++ cfg.lintFlags
              ++ (cfg.includePaths |> map (path: "-I${path}"))
              ++ [
                # UASM always writes an error file, by default into the cwd.
                {__raw = ''function() return "-Fw" .. vim.fn.tempname() end'';}
              ]
              ++ lib.optional is64bit {
                __raw = ''
                  function()
                    return vim.fn.search([[\c^\s*\.model\>]], "nw") > 0 and "-omf" or "-win64"
                  end
                '';
              };
            # The `file` group drops errors located in included files.
            parser.__raw = ''
              require("lint.parser").from_pattern(
                "^(.+)%((%d+)%) : (%a+) (%w+): (.+)$",
                { "file", "lnum", "severity", "code", "message" },
                {
                  Error = vim.diagnostic.severity.ERROR,
                  Warning = vim.diagnostic.severity.WARN,
                },
                { source = "uasm" }
              )
            '';
          };
        };
      };

      # A project's own `.asm-lsp.toml` replaces this one entirely.
      xdg.configFile."asm-lsp/.asm-lsp.toml".source = (pkgs.formats.toml {}).generate "asm-lsp.toml" {
        default_config = {
          assembler = "masm";
          instruction_set =
            if is64bit
            then "x86/x86-64"
            else "x86";
          # These come from gcc/clang, which reject MASM syntax; UASM lints instead.
          opts = {
            diagnostics = false;
            default_diagnostics = false;
          };
        };
      };
    };
  };
}
