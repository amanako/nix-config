# MASM in nixvim

Support for MASM (Microsoft Macro Assembler), split into two aspects:

- `nixvim.plugins.masm`: highlighting, completions and hover docs (`asm-lsp`), and
  linting on save (UASM, a MASM-compatible assembler).
- `nixvim.plugins.masm.debugger`: builds a program for Linux and steps through it in
  gdb. Includes `nixvim.plugins.masm`.

Include one of them in a user aspect, next to `nixvim.entry`.

## Settings

All settings are optional and go in the user entry:

```nix
settings.nixvim.plugins.masm = {
  architecture = "x86-64";
  fileExtensions = ["asm" "inc"];
  includePaths = ["/home/user/irvine"];
  debugger.breakpoints = ["completed"];
};
```

| Setting | Default | Description |
| --- | --- | --- |
| `architecture` | `"x86"` | `"x86"` or `"x86-64"`. Selects the documented instruction set and how files without `.model` are assembled. |
| `fileExtensions` | `["asm"]` | File extensions to open as MASM. |
| `includePaths` | `[]` | Directories searched for `include` files, besides the one of the source file. |
| `lintFlags` | `["-Zne" "-nomlib"]` | Additional UASM flags for linting. The default turns off UASM's own extensions and macros. |
| `debugger.entryPoint` | `"main"` | Procedure or label the program starts at. |
| `debugger.breakpoints` | `[]` | Further procedures or labels to stop at. |

- Files with a `.model` directive are never treated as 64-bit, whatever `architecture` is.
- `asmsyntax=<filetype>` in the first five lines of a file overrides its filetype, e.g.
  `; asmsyntax=nasm`.
- A project's own `.asm-lsp.toml` replaces the generated one entirely. It should set
  `assembler = "masm"` and turn diagnostics off, since those come from gcc or clang.

## Debugging

Run `:MasmDebug` in Neovim or `asmdbg FILE.asm` in a terminal. The program stops at the
entry point, with registers and instructions on screen.

| Command | Description |
| --- | --- |
| `si` | Run one instruction. Enter repeats the last command. |
| `ni` | Same, but run a whole `call` at once. |
| `continue` | Run to the next breakpoint. |
| `break NAME` | Add a breakpoint. |
| `x/4wx $esp` | Show the top of the stack (`x/4gx $rsp` in 64-bit programs). |
| `run` | Start again. |
| `quit` | Exit. |

Labels inside a procedure are private to it. Write them with two colons (`sum_loop::`) to
use them as breakpoints.

End the program with `hlt` to stop there with the registers intact. Linux does not allow
that instruction in normal programs, so gdb reports a segmentation fault when it runs.

## Limitations

- Programs must be 32-bit with `.model flat`, or 64-bit without `.model`. 16-bit DOS
  programs are linted, but cannot be debugged.
- The C library is not linked, so calling e.g. `printf` fails to build.
- gdb shows the assembled instructions instead of the source, because UASM has no line
  information for Linux programs.
- Errors inside included files are not shown, only those they cause in the open file.
- UASM stops after its first pass when it finds errors, so fixing them can reveal more.
