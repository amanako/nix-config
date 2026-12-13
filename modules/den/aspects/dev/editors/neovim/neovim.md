# Neovim (native + lazy.nvim)

`den.aspects.dev.editors.neovim` installs Neovim Nightly (via
`neovim-nightly-overlay`), enables `programs.nix-ld` on NixOS for Mason/native
binaries, persists `.local/share/nvim` and `.local/state/nvim`, and links the
Lua configuration out-of-store so edits apply immediately without rebuilding.

<!-- toc -->

- [Enabling and requirements](#enabling-and-requirements)
- [Managing Lua plugins (`lazy.nvim`)](#managing-lua-plugins-lazynvim)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and requirements

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  den.aspects.dev.editors.neovim
];
```

- **`user.repoRoot` must be set.** The aspect links `~/.config/nvim` using
  `mkOutOfStoreSymlink` to `${user.repoRoot}/modules/den/aspects/editors/neovim/nvim`.
- **`defaultEditor`** is enabled automatically when `user.preferences.editor == "nvim"`.
- **Included tooling:** `lazy-nvim`, `nvim-treesitter.withAllGrammars`, `wget`,
  `fd`, `tree-sitter`, `wl-clipboard`, `luacheck`, `libclang`, `prettier`,
  `stylua`, `nixfmt`, `chafa`, and `cargo`, plus `LIBRARY_PATH` /
  `PKG_CONFIG_PATH` wrapper args for native builds.

## Managing Lua plugins (`lazy.nvim`)

Because `~/.config/nvim` is an out-of-store symlink, editing Lua files or
updating `lazy-lock.json` takes effect on the next `nvim` launch without `just rs`.

## Caveats

- **Note the symlink path.** `neovim.nix` currently points at
  `${user.repoRoot}/modules/den/aspects/editors/neovim/nvim`; verify that path
  matches your checkout or prefer `nixvim` (`modules/den/aspects/dev/editors/nixvim/nixvim.md`).
- **Do not combine with `nixvim`.** Choose either `dev.editors.neovim` or
  `nixvim.full` per user.
