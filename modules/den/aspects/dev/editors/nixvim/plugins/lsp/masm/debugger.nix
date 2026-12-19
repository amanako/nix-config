{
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
  nixvim.plugins.masm.debugger = {
    description = ''
      `asmdbg` and `:MasmDebug`, which build a MASM file for Linux and step through it in gdb.
    '';

    includes = [nixvim.plugins.masm];

    userSettings = {
      entryPoint = mkOption {
        type = types.str;
        default = "main";
        example = "_start";
        description = "Procedure or label the program starts at. The debugger stops there first.";
      };

      breakpoints = mkOption {
        type = types.listOf types.str;
        default = [];
        example = ["completed"];
        description = ''
          Further procedures or labels to stop at; files without them are unaffected.
          Labels inside a procedure must be written as `name::` to be found.
        '';
      };
    };

    hm = {
      pkgs,
      user,
      ...
    }: let
      cfg = user.settings.nixvim.plugins.masm;
      inherit (cfg.debugger) breakpoints entryPoint;

      includeFlags = map (path: "-I${path}") cfg.includePaths |> lib.escapeShellArgs;
      breakpointFlags =
        [entryPoint]
        ++ breakpoints
        |> lib.concatMap (name: ["-ex" "break ${name}"])
        |> lib.escapeShellArgs;

      asmdbg = pkgs.writeShellApplication {
        name = "asmdbg";
        runtimeInputs = with pkgs; [
          binutils
          coreutils
          gdb
          gnugrep
          uasm
        ];
        text = ''
          if [ $# -ne 1 ] || [ ! -f "$1" ]; then
            echo "Usage: asmdbg FILE.asm" >&2
            exit 2
          fi

          if grep -qiE '^[[:space:]]*\.model[[:space:]]+flat' "$1"; then
            format=elf
            emulation=elf_i386
          ${lib.optionalString (cfg.architecture == "x86-64") ''
            elif ! grep -qiE '^[[:space:]]*\.model' "$1"; then
              format=elf64
              emulation=elf_x86_64
          ''}
          else
            echo "asmdbg: unsupported memory model for ${cfg.architecture}; 32-bit programs need '.model flat'." >&2
            exit 1
          fi

          out="''${XDG_CACHE_HOME:-$HOME/.cache}/asmdbg"
          mkdir -p "$out"

          # -zcw keeps names undecorated, -Zf exports labels written as `name::`.
          # With -q, stdout only carries color codes; errors go to stderr.
          uasm -q "-$format" -zcw -Zf ${includeFlags} -Fo"$out/program.o" -Fw"$out/errors" "$1" >/dev/null
          ld -m "$emulation" -e ${lib.escapeShellArg entryPoint} -o "$out/program" "$out/program.o"

          gdb -q \
            -ex "set debuginfod enabled off" \
            -ex "set confirm off" \
            -ex "set disassembly-flavor intel" \
            -ex "set breakpoint pending off" \
            ${breakpointFlags} \
            -ex "run" \
            -ex "layout asm" \
            -ex "layout regs" \
            "$out/program"
        '';
      };
    in {
      home.packages = [asmdbg];

      programs.nixvim.userCommands.MasmDebug = {
        desc = "Build the current MASM file and step through it in gdb.";
        command.__raw = ''
          function()
            vim.cmd.update()
            local file = vim.api.nvim_buf_get_name(0)
            vim.cmd.tabnew()
            local buf = vim.api.nvim_get_current_buf()
            vim.fn.jobstart({ "${lib.getExe asmdbg}", file }, {
              term = true,
              -- Keep the tab open on failure, so build errors stay readable.
              on_exit = function(_, code)
                if code == 0 and vim.api.nvim_buf_is_valid(buf) then
                  vim.api.nvim_buf_delete(buf, { force = true })
                end
              end,
            })
            vim.cmd.startinsert()
          end
        '';
      };
    };
  };
}
