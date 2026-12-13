# Nix & Lix configuration

| Aspect | Scope | Purpose |
|---|---|---|
| `den.aspects.core.nix.common` | host | Parallel builds/substitutions (`max-jobs`, `cores`), `@wheel` trusted users, `.cache/nix` persistence, repo `nixConfig`. |
| `den.aspects.core.nix.lix` | host | Replaces Nix with `pkgs.lixPackageSets.latest.lix` (plus `nixpkgs-review`, `nix-eval-jobs`, `nix-fast-build`, `colmena`). |
| `den.aspects.core.nix.nh` | host / user | Enables `nh` with weekly store cleanup (`--keep 10 --keep-since 5d`), pointed at `entity.repoRoot`. |
| `den.aspects.core.nix.gc` | host / user | Enables automatic weekly `nix.gc` (`--delete-older-than 7d --ask`). |

<!-- toc -->

- [Enabling](#enabling)
- [Requirements (`repoRoot` for `nh`)](#requirements-reporoot-for-nh)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.core.nix.common
  den.aspects.core.nix.lix
  den.aspects.core.nix.nh
];
```

`core.nix.common` also contributes to the repository's `flake-file.nixConfig`
(`auto-optimise-store = true`,
`accept-flake-config = true`, and `pipe-operators`/`pipe-operator`), and
persists `.cache/nix` for users via `provides.to-users` so fetcher/eval caches
survive reboots. It includes `core.nix.fleet-caches`, which substitutes from binary
caches other hosts serve (see [harmonia.md](../../sys/harmonia.md)).

## Requirements (`repoRoot` for `nh`)

`core.nix.nh` passes `entity.repoRoot` to `programs.nh.flake`. Both
`host.repoRoot` and `user.repoRoot` default to `null`, so set `repoRoot` on the
host (or on a primary user) when including `core.nix.nh` — otherwise `programs.nh.flake`
evaluates to `null`:

```nix
# modules/hosts/<host>/entry/<host>.nix (or primary user entry)
repoRoot = "/home/<user>/nix-config";
```

## Caveats

- **Do not enable both `core.nix.nh` clean and `core.nix.gc` unintentionally**
  unless you want two weekly timers; `nh` already configures `programs.nh.clean`.
- **Rebuilding `flake.nix`:** `core.nix.common` and `core.nix.lix` contribute to
  `flake-file.nixConfig`. Run `just fw` if you add or remove `flake-file`
  settings.
