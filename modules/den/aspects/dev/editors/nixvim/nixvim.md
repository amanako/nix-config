# Nixvim (`nixvim`)

`modules/den/aspects/dev/editors/nixvim/` exposes the `nixvim` den namespace
(`inputs.den.namespace "nixvim" false`), configuring Neovim declaratively in Nix
via [nixvim].

| Attribute | Purpose |
|---|---|
| `nixvim.full` | All nixvim aspects (auto-generated namespace aggregator). |
| `nixvim.entry` | Core `programs.nixvim` setup, `mapleader = " "`, `hiPrio` package, and `.local/share/nvim` / `.local/state/nvim` persistence. |
| `nixvim.plugins.snacks-dashboard` | Snacks dashboard & project picker (requires `projectDirs` setting). |
| `nixvim.plugins.dbee` | Database client (`<leader>db`) with `cmp-dbee` SQL completions. |

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Snacks dashboard (`projectDirs`)](#snacks-dashboard-projectdirs)
- [Database client (`dbee`)](#database-client-dbee)
- [Preference integration](#preference-integration)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/users/<user>/aspect/<user>.nix
includes = [
  nixvim.full
];

# modules/users/<user>/entry/<user>.nix
settings.nixvim.plugins.snacks-dashboard.projectDirs = [
  "~/Dev/Projects"
  "~/nix-config"
];
```

## Snacks dashboard (`projectDirs`)

When `nixvim.plugins.snacks-dashboard` is included (including via
`nixvim.full`), `user.settings.nixvim.plugins.snacks-dashboard.projectDirs`
**must** be set to a non-empty list of directory paths:

- Scanned by Snacks' project picker (`<leader>fp` and `p` on the dashboard) for
  `.jj`, `.git`, and `flake.nix` markers.
- New projects created from the dashboard (`n`) are initialized with `jj git init`
  inside the **first** directory in `projectDirs`.

## Database client (`dbee`)

`nixvim.plugins.dbee` reads connections from:

1. the `DBEE_CONNECTIONS` environment variable (`EnvSource`), and
2. `stdpath("state")/dbee/persistence.json` (`FileSource`, covered by
   `nixvim.entry`'s `.local/state/nvim` persistence).

Keymaps: `<leader>db` toggles the DBee UI; `BB` (normal/visual) runs the
file/selection. SQL buffers automatically add `dbee` completions to `blink-cmp`.

## Preference integration

`nixvim.entry` sets `programs.nixvim.defaultEditor = user.preferences.editor == "nvim"`
and wraps `config.programs.nixvim.build.package` with `lib.hiPrio` so it takes
precedence over the plain `pkgs.neovim` installed by `basic.preferences-installer`.

## Caveats

- **Do not include both `nixvim.entry` and `dev.editors.neovim`.** Both claim
  `bin/nvim` and `.local/{share,state}/nvim`; pick one Neovim distribution per
  user.
- **`projectDirs` has no default.** Forgetting it when `nixvim.full` is included
  fails evaluation.

[nixvim]: https://github.com/nix-community/nixvim
