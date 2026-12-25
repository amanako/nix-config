# Neovim (native + lazy.nvim)

`den.aspects.dev.editors.neovim` installs Neovim Nightly (via
`neovim-nightly-overlay`), enables `programs.nix-ld` on NixOS for Mason/native
binaries, persists `.local/share/nvim` and `.local/state/nvim`, and links the
Lua configuration out-of-store so edits apply immediately without rebuilding.

<!-- toc -->

- [Requirements](#requirements)
- [Managing Lua plugins (`lazy.nvim`)](#managing-lua-plugins-lazynvim)
- [Caveats](#caveats)

<!-- tocstop -->

## Requirements

- **`user.repoRoot` must be set.** The aspect links `~/.config/nvim` using
  `mkOutOfStoreSymlink` to `${user.repoRoot}/modules/den/aspects/dev/editors/neovim/nvim`.

## Managing Lua plugins (`lazy.nvim`)

Because `~/.config/nvim` is an out-of-store symlink, editing Lua files or
updating `lazy-lock.json` takes effect on the next `nvim` launch without `just rs`.

## Caveats

- **Do not combine with `nixvim`.** Choose either `dev.editors.neovim` or
  `nixvim.full` per user.
