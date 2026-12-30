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
  nixvim.plugins.masm.with-debugger = {
    description = ''
      `asmdbg` and `:MasmDebug`, which build a MASM file for Linux and step through it in gdb or Seer.
    '';

    includes = [nixvim.plugins.masm];

    persistUser = {user, ...}: {
      directories =
        lib.optional
        (user.settings.nixvim.plugins.masm.with-debugger.interface == "seer")
        ".config/seergdb";
    };

    userSettings = {
      interface = mkOption {
        type = types.enum ["gdb" "seer"];
        default = "gdb";
        example = "seer";
        description = "Debugger to open: gdb in the terminal, or Seer, a graphical frontend for it.";
      };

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
      inherit (cfg.with-debugger) breakpoints entryPoint interface;

      includeFlags = cfg.includePaths |> map (path: "-I${path}") |> lib.escapeShellArgs;
      breakpointNames = lib.escapeShellArgs ([entryPoint] ++ breakpoints);

      # Seer rewrites its configuration, so this is only a starting point.
      seerConfig = pkgs.writeText "seergdb.conf" (lib.generators.toINI {} {
        assembly.assemblydisassemblyflavor = "intel";
        variablemanagerwindow.tabcurrent = "Registers";
        stackmanagerwindow.tabcurrent = "Stack";
      });

      launch = {
        gdb = ''
          gdb -q \
            -ex "set debuginfod enabled off" \
            -ex "set confirm off" \
            -ex "set disassembly-flavor intel" \
            -x "$out/breakpoints" \
            -ex "run" \
            -ex "layout src" \
            -ex "layout regs" \
            "$out/program"
        '';

        seer = ''
          config="''${XDG_CONFIG_HOME:-$HOME/.config}/seergdb/seergdb.conf"
          if [ ! -e "$config" ]; then
            install -Dm644 ${seerConfig} "$config"
          fi

          ${lib.getExe pkgs.seer} \
            --gdb-program ${lib.getExe pkgs.gdb} \
            --bl "$out/breakpoints" \
            --run "$out/program"
        '';
      };

      asmdbg = pkgs.writeShellApplication {
        name = "asmdbg";
        runtimeInputs = with pkgs; [
          binutils
          coreutils
          gdb
          gnugrep
          python3Minimal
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
            bits=32
          ${lib.optionalString (cfg.architecture == "x86-64") ''
            elif ! grep -qiE '^[[:space:]]*\.model' "$1"; then
              format=elf64
              emulation=elf_x86_64
              bits=64
          ''}
          else
            echo "asmdbg: unsupported memory model for ${cfg.architecture}; 32-bit programs need '.model flat'." >&2
            exit 1
          fi

          out="''${XDG_CACHE_HOME:-$HOME/.cache}/asmdbg"
          mkdir -p "$out"

          # -zcw keeps names undecorated, -Zf exports labels written as `name::`.
          # With -q, stdout only carries color codes; errors go to stderr.
          uasm -q "-$format" -zcw -Zf ${includeFlags} \
            -Sg -Fl="$out/program.lst" -Fo"$out/program.o" -Fw"$out/errors" "$1" >/dev/null

          python3 ${./line-info.py} "$(realpath "$1")" "$out/program.lst" $((bits / 8)) > "$out/lines.s"
          as "--$bits" -o "$out/lines.o" "$out/lines.s"
          ld -m "$emulation" -e ${lib.escapeShellArg entryPoint} -o "$out/program" "$out/lines.o" "$out/program.o"

          # gdb stops reading the file at the first unknown name, so leave those out.
          symbols=$(nm --format=just-symbols "$out/program")
          names=(${breakpointNames})
          for name in "''${names[@]}"; do
            if grep -qxF -- "$name" <<< "$symbols"; then
              echo "break $name"
            fi
          done > "$out/breakpoints"

          ${launch.${interface}}
        '';
      };
    in {
      home.packages = [asmdbg];

      programs.nixvim.userCommands.MasmDebug = {
        desc = "Build the current MASM file and step through it in the debugger.";
        command.__raw =
          {
            gdb = ''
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

            seer = ''
              function()
                vim.cmd.update()
                local file = vim.api.nvim_buf_get_name(0)
                vim.system({ "${lib.getExe asmdbg}", file }, { detach = true, text = true }, function(result)
                  if result.code ~= 0 then
                    vim.schedule(function()
                      vim.notify(vim.trim(result.stderr), vim.log.levels.ERROR, { title = "asmdbg" })
                    end)
                  end
                end)
              end
            '';
          }
          .${
            interface
          };
      };
    };
  };
}
