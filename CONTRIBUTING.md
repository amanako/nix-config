# Contributing

Issues, questions and pull requests are very welcome, including small ones such as typos or a step in
the docs that didn't work for you. This is the configuration of real machines, so not every
feature will fit. If you plan something large make sure to open an issue first.

AI-assisted contributions are welcome as well.

The repository lives on [Codeberg](https://codeberg.org/amanako/nix-config). The one on [GitHub](https://github.com/amanako/nix-config) is
a mirror that gets overwritten, with disabled pull requests and issues so if possible open issues and pull requests on Codeberg.

## Making a change

1. `dev` is the default target, so branch off of it and not `main`.
2. Enter the dev shell with `direnv allow .` or if direnv is not used `nix develop --accept-flake-config`, and run
   `pre-commit install` once. The hooks then format what you commit, so there is no need to run
   formatters yourself. jj doesn't run git hooks so in that case use `pre-commit run --all-files`.
3. Make the change. These explain how things fit together:
   - [docs/using-aspects.md](docs/using-aspects.md): including and configuring aspects.
   - [docs/settings.md](docs/settings.md): adding settings to an aspect.
   - [docs/design.md](docs/design.md): conventions, and the reasons behind them.
   - [AGENTS.md](AGENTS.md): written for AI agents, but also represents the most complete list of pitfalls.
4. `git add` new files, as Nix ignores untracked ones without saying so.
5. Run `just fcheck`. It evaluates every host and needs none of the secrets.
6. Run `just check-aspects <path>` for the aspects you changed, such as `just check-aspects nixvim.plugins`, and
   `just check-aspects probes`, which takes a few minutes. CI doesn't run these for pull requests.
7. Open a pull request into `dev`. CI runs the checks of step 5.

Some things the checks will ask of you:

- **Every aspect has to work alone.** If yours needs a setting or filesystem that only the host or user can provide, add it
  to [`modules/checks/_aspects-alone.nix`](modules/checks/_aspects-alone.nix). An aspect doing something different next to another
  one, or without it, also deserves a probe in [`modules/checks/probes.nix`](modules/checks/probes.nix).
- **`flake.nix` is generated.** Declare inputs in the module using them and
  run `just fwrite`.

Please leave `flake.lock` updates out unless the change needs them. CI makes those.

## Commits

Titles follow [Conventional Commits](https://www.conventionalcommits.org), with the affected
part as the scope: `fix(niri): ...`, `docs: ...`. Keep unrelated changes in separate commits.

The commit introducing something new, such as an editor, compositor or service, has its category as the scope and
names it in the title. Later ones use its own name:

```
feat(sys): introduce restic by collecting what to back up
feat(restic): add an append-only server
```

## Documentation

Document what the config can't show: steps outside of it, reasons and surprises. Options,
defaults and keybinds belong in the code and its descriptions, where they can't go stale. A page about
one feature goes next to its aspect, everything else (cross-cutting concerns) into [docs](docs). Use placeholders
instead of actual host names, addresses and domains.

## Licence

Contributions are licensed under the repository's [MIT licence](LICENSE).
