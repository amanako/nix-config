# AGENTS.md

<!-- toc -->

- [Mental model: the den architecture](#mental-model-the-den-architecture)
- [The `settings` namespace (the core gotcha)](#the-settings-namespace-the-core-gotcha)
- [Quirks: cross-aspect data collection](#quirks-cross-aspect-data-collection)
- [Classes and the `hm` shorthand](#classes-and-the-hm-shorthand)
- [Cross-scope membership checks (`hasAspect` is projected)](#cross-scope-membership-checks-hasaspect-is-projected)
- [Namespaces](#namespaces)
- [`provides.to-users`](#providesto-users)
- [`provides.to-hosts`](#providesto-hosts)
- [Entity kinds: where an aspect may be included](#entity-kinds-where-an-aspect-may-be-included)
- [`flake.nix` is generated — do not edit it by hand](#flakenix-is-generated--do-not-edit-it-by-hand)
- [Commands](#commands)
  * [Validation (mirrors CI)](#validation-mirrors-ci)
- [Formatting and pre-commit](#formatting-and-pre-commit)
  * [Do not manually run the formatter](#do-not-manually-run-the-formatter)
  * [Do not commit](#do-not-commit)
- [Style conventions (from `docs/design.md`)](#style-conventions-from-docsdesignmd)
- [Adding things](#adding-things)
- [Important gotchas](#important-gotchas)
- [Useful references](#useful-references)

<!-- tocstop -->

Guidance for AI agents working in this repository. This is a NixOS system
configuration built on the [den](https://den.denful.dev) framework, composed
with `flake-parts`, `import-tree`, and `flake-file`. Most non-obvious behavior
comes from how den wires things together, so read this before editing.

## Mental model: the den architecture

The repo is **not** a flat collection of NixOS modules. It is a den "system" with
three kinds of modules under `modules/`:

- **Aspects** (`modules/den/aspects/**` and `modules/{hosts,users}/*/aspect/**`)
  are reusable, composable units of configuration. An aspect is any module that
  sets `den.aspects.<path> = { ... }`. Aspects declare what they _include_, what
  they _configure_ (per class), and what _settings/quirks_ they expose.
- **Entries** (`modules/{hosts,users}/*/entry/**`) instantiate concrete hosts and
  users and compose aspects via attribute paths:
  - Host: `den.hosts.<architecture>.<hostname> = { ... }`
  - User: `den.hosts.<architecture>.<hostname>.users.<username> = { ... }`
- **Schema** (`modules/den/schema/**`) defines the den batteries and, most
  importantly, **auto-generates the `settings` namespace** for each entity from
  the aspect tree (see below). Host schema lives in `modules/den/schema/host`,
  user schema in `modules/den/schema/user`.

Everything under `modules/` is loaded **recursively by `import-tree`** (see
`flake.nix` output: `inputs.import-tree ./modules`). `import-tree` imports every
`.nix` file unless its name/folder is prefixed with `_`. It only sees files that
are **tracked by git**, so `git add` new files or they will be silently ignored.

> Rule of thumb: add new configuration by creating an **aspect** under
> `modules/den/aspects/...` (or extend an existing host/user aspect under
> `modules/{hosts,users}`), then pull it in via `includes` from an entry or
> parent aspect. Do not hand-write one giant module.

## The `settings` namespace (the core gotcha)

Hosts and users expose a single typed `settings` option whose sub-options are
**generated automatically** from the aspects they include. An aspect declares its
own settings under `hostSettings` (host-relevant) or `userSettings` (user-relevant),
each a plain attrset of `mkOption`s (or a function `{host, ...}` / `{user, ...}`
that returns one). `modules/den/schema/{host,user}/settings.nix` walk the aspect
tree with `amanako.lib.mkSettings` (`modules/den/lib/mk-settings.nix`) and build
the matching submodule. The generator there is adapted from
sini's
[Typed per-aspect settings in Den](https://gist.github.com/sini/c67ccc0d38983e6636ba408e042e36be)
how-to (which covers a single `settings` key on host); this repo generalizes it
to the `userSettings`/`hostSettings` reserved keys plus an inclusion-pruning
layer.

Consequences that are easy to get wrong:

- A setting attrpath mirrors the aspect attrpath. In entries you write e.g.
  `settings.dev.tools.git.username` for `den.aspects.dev.tools.git` (in
  `modules/users/<user>/entry/<user>.nix`), or
  `settings.core.impermanence.persistenceDir` for
  `den.aspects.core.impermanence` (in
  `modules/hosts/<host>/entry/<host>.nix`).
- Settings are **pruned**: only aspects the entity itself includes produce
  settings, plus what the other side sends: a host's `hostSettings` from its
  users' `provides.to-hosts`, a user's `userSettings` from its host's
  `provides.to-users`. Otherwise a host doesn't get the `hostSettings` of aspects
  its users include, nor a user the `userSettings` of aspects its host includes
  (see `modules/checks/settings-scope.nix`). If you add an aspect to `includes`, its settings
  appear; remove it and they vanish from the type. To know what a host includes
  itself, use `amanako.lib.ownAspects {inherit host;}` (or
  `amanako.lib.includesAspect` for one aspect), not `host.aspects`.
- **Never read `settings` in an `includes`** (host's or user's): they are generated from
  the includes, so it recurses infinitely. A value deciding an include is an option of the
  entity instead (`host.dev.shells.fallback`, see `docs/settings.md`).
- **Declaration is decoupled from consumption.** An aspect that sets
  `userSettings`/`hostSettings` does **not** have to read it back, and does not
  have to do so inside an `hm`/`nixos` lambda. Any aspect can read any
  `settings.<aspectPath>.<option>` by attrpath — `userSettings` is effectively a
  typed, tree-addressable config bus. Example: `awww.script` declares settings
  while the sibling `awww.service-settings` reads them (and cross-references them
  as defaults); `script`'s own `hm` reads both. See `docs/settings.md`.
- Aspects commonly read their _own_ settings inside their class lambda via the
  entity arg, e.g. `cfg = host.settings.core.impermanence;` (see
  `modules/den/aspects/core/impermanence/impermanence.nix`), or
  `cfg = user.settings.dev.tools.git;` (see `modules/den/aspects/dev/tools/git.nix`).
- `hostSettings` / `userSettings` / `hostSecrets` are **reserved key names** (`den.reservedKeys`);
  do not reuse them for other purposes.

## Quirks: cross-aspect data collection

When several aspects contribute pieces to one result, den uses **quirks** instead
of custom classes. A quirk is a declared data channel (e.g. `niriSettings`,
`persistHost`, `persistUser`, `zenProfileSettings`). Individual aspects push data
into the quirk name (a top-level key on the aspect attrset), and a **collector**
aspect folds all contributions together and applies them.

Key examples:

- `den.quirks.persistUser` / `den.quirks.persistHost` gather directories/files
  to persist under impermanence. Aspects set `persistUser.directories = [...]`;
  `modules/den/aspects/core/impermanence/persist-user-collector.nix` concatenates
  and de-duplicates everything (`amanako.lib.mergePersistence`, shared with the
  host collector) and writes `home.persistence.<dir>`.
- `den.quirks.niriSettings` gathers `programs.niri.settings` fragments; aspects
  set `niriSettings.<attr> = ...` (see
  `modules/den/aspects/utilities/browsers/zen-browser/zen-browser.nix`).
- `zen-browser.profile-settings-collector` merges a list of setting aspects (some
  of which are functions receiving `{pkgs, lib, inputs', zenSearchEngines}`)
  with `strictMerge` (`modules/den/aspects/utilities/browsers/zen-browser/profile-settings-collector.nix`).

Collectors of nested attrset quirks (niri, zen, fcitx5, disko) merge with the
`amanako.lib.strictMerge` (`modules/den/lib/strict-merge.nix`), **not**
`lib.foldl lib.recursiveUpdate {}`, which silently keeps the last
contribution. `strictMerge` deep-merges attrsets, concatenates lists, honours
`lib.mkDefault`/`lib.mkOverride` priorities, and turns unequal leaves at the
winning priority into assertions naming the quirk and attrpath. When an aspect
provides a value others may replace (e.g. base niri look vs. a desktop shell),
wrap it in `lib.mkDefault` instead of relying on fold order. Priorities only
reach `strictMerge` where the quirk's type keeps values raw (`types.attrs`):
den checks each contribution against a typed quirk (submodule, `listOf`, …)
on its own, which resolves a `lib.mkDefault` there before the collector runs. Stylix quirks are
merged with `lib.mkMerge`, where stylix's typed options enforce the same.

A collector is an internal part of the aspect that includes it: mark it with
`partOf = den.aspects.<path>;` (or a namespace aspect, `partOf = niri.entry;`).
Including it without that aspect then fails the build and names the aspect to
include. Do the same for any other subaspect that only makes sense inside its
parent (`core.disks.image-builder`). Leave it unmarked when several aspects
include it (`ui.bars.conflict-manager`) or when every host has it (`basic`).

Such a part has no settings of its own (`aspect-coverage` checks): nobody
includes it by name, so declare them on the aspect it is part of and read them
there, as `core.disks.disko-collector` does with `settings.core.disks`.

Prefer quirks over guard-logic custom classes whenever multiple aspects feed one
output. See `docs/design.md` "Quirks as Top Priority".

## Classes and the `hm` shorthand

Aspect lambdas are keyed by den **class**: `nixos = {pkgs, ...}: {...}` configures
NixOS, `hm = {pkgs, ...}: {...}` (or `{user, ...}`) configures Home Manager. The
repository deliberately uses Home Manager **as a NixOS module**, not standalone
(see `docs/tips.md`).

`hm` is a shorthand: `modules/den/classes/hm.nix` declares `den.classes.hm`, and
`modules/den/policies/hm-shorthand.nix` routes it into the real `homeManager`
class via `den.lib.policy.route`. Write `hm = ...` in aspects; it becomes
`homeManager`. User schema default classes are `["homeManager"]`
(`modules/den/schema/user/default.nix`).

## Cross-scope membership checks (`hasAspect` is projected)

`host.hasAspect` / `user.hasAspect` are **scope-projected**: inside a class
lambda that runs at a _descendant_ scope (e.g. an `hm` lambda for a user aspect,
or any lambda bound to a child entity), `host.hasAspect X` answers "is `X`
delivered INTO this active scope (i.e. provided to this user)?", NOT "does the
host include `X`?". Concretely, `den.aspects.core.impermanence` is included at
host level but only `provides.to-users` its `persist-user-collector` (not the
aspect itself), so `host.hasAspect den.aspects.core.impermanence` returns
`false` from a user-scope `hm` even though the host clearly has it. This is a
classic source of "works at host scope, blank at user scope" bugs.

Ask membership with `amanako.lib.includesAspect`
(`modules/den/lib/own-aspects.nix`). On hosts, always use it to ask whether the
host includes an aspect itself:

- `amanako.lib.includesAspect {inherit host;} den.aspects.<path>`: whether the
  host includes the aspect itself. It answers the same from every scope: a
  host's `nixos`, a user's `hm` (`security.sops`), or another host's
  `hostSettings` (`core.hardware.usb-gadget-ether-host` scanning `den.hosts`).
  Unlike `host.hasAspect`, it leaves out what the host's users include. That is
  the answer you want here: the `host-aspects`/`user-aspects` batteries are not
  used, so a user's includes never configure its host (only
  `provides.to-hosts` does). For the same reason it is `false` for an aspect
  only the host's users include, even when that aspect's `provides.to-hosts`
  reaches the host. To ask whether the host received such content, read its
  effect in `config` instead.
- `amanako.lib.includesAspect {inherit host; entity = user;} den.aspects.<path>`:
  whether the user includes it, counting what its host sends it through
  `provides.to-users`.
- A renamed or moved aspect fails at the call site instead of answering `false`.
- Use it for users too, rather than `user.hasAspect`, which only counts aspects whose
  content landed in the user: it is `false` in `hm` for an included aspect with only
  `userSettings`, `includes` or `provides.to-hosts`.
- The one place for `user.hasAspect` is the condition of a `den.lib.policy.when`, where the
  includes aren't complete yet and `includesAspect` can't work. Only ask there
  whether an aspect **is** included (`dev.shells.nushell.zellij`). Den asks again after
  a "no", but not after a "yes", so `!user.hasAspect X` can hold before den has seen `X`.
  Decide that in the class lambda with `includesAspect` instead. If it decides over an
  include, make the condition fail the first time, as `dev.shells` does for its fallback shell.
- Namespace aspects (`noctalia.entry`) work the same. Groups (`._`) and inline
  aspects have no path, so asking for one throws.

Don't use the `settings` tree as a membership test
(`lib.hasAttrByPath [...] host.settings`): an aspect without settings has no
path there, and an entity also gets settings for what the other side sends it
(see "The `settings` namespace"). Probe it only to read a value that may be
absent. Reading the **concrete effect** the aspect produces, e.g.
`config.home.persistence` for impermanence, needs no membership query at all.

## Namespaces

Larger flake projects that provide many aspects (zen-browser, niri, noctalia,
nixvim) are brought in as den **namespaces** via `inputs.den.namespace "name" false`
(e.g. `modules/den/aspects/utilities/browsers/zen-browser/zen-browser.nix`).
Each has an `.entry`, which imports the program's module and enables it. Every
other aspect of the namespace includes it (`includes = [nixvim.entry];`), directly or
through another one, so that it works alone; `aspect-coverage` fails on one that doesn't. The `niri` aspect of
a desktop shell includes only the shell's `entry`, not niri. Namespaces may expose a `.full` aggregator (`zen-browser.full`, `niri.full`,
`noctalia.full`) and `._` (all direct subaspects). Include these via
`includes` rather than listing every sub-aspect. Namespace aspects are also
supported by the settings generator: their `userSettings`/`hostSettings` are
folded in from `den.ful` and pruned into the entity's `settings` tree like local
aspects (see `docs/settings.md` "Namespace aspects").

## `provides.to-users`

A host aspect can inject aspects into its users using
`provides.to-users.includes = [ ... ]`. Example:
`den.aspects.core.impermanence` exposes
`den.aspects.core.impermanence.persist-user-collector` to its users
(`modules/den/aspects/core/impermanence/impermanence.nix`). Use this for
host-driven, user-wide config rather than duplicating includes per user.

A host aspect's plain `hm` does **not** reach the host's users (the `host-aspects`
battery is deliberately not included). Include the aspect on the user, or use
`provides.to-users`.

A user opts out of what its host sends with `excludes = [den.aspects.<aspect>];`
on the user's aspect (`admits` doesn't apply to `provides.to-users`). A user
including the aspect itself as well gets it once. `extra.stylix` sends itself to
its users this way, and its `nixos` half turns stylix's own Home Manager
integration off for users who opted out.

## `provides.to-hosts`

A plain `nixos` in an aspect included by a **user** stays with the user and never
reaches the host (den #694; `den.migrations.user-host-content.acknowledged` is set
in `modules/den/schema/host/default.nix`), and den doesn't warn about it. If the
host needs the config, write `provides.to-hosts.nixos = ...` instead;
`den.batteries.mutual-provider` delivers it. This also works when a host includes the
aspect. Keep plain `nixos` for aspects that hosts include, and for aspects whose
`nixos` half should only apply where a host includes them (e.g. `core.nix.nh`).

## Entity kinds: where an aspect may be included

`basic.entity-kinds-checker` runs on every host and compares each aspect's content
with who includes it (`amanako.lib.checkEntityKinds`, `modules/den/lib/entity-kinds.nix`):

- Only host content (`nixos`, `hostSettings`, host quirks, ...) on a user, or only
  user content (`hm`, `userSettings`, user quirks, ...) on a host, fails the build.
- A user including an aspect whose host half (`nixos` or a host quirk) never reaches
  the host, because the host doesn't include the aspect, is a warning.
- An entity including an aspect that only has classes the entity doesn't receive,
  e.g. `hm` for a user without `homeManager` in `classes`, is a warning.

Set `entityKinds = ["host"]`, `["user"]` or both on an aspect to replace the guess,
which also silences the warnings. Content counts even when it is empty
(`nixos = {}`). `provides.to-hosts` delivers only `nixos`, never quirks.

A quirk's kind is that of the class lambdas taking it as an argument (`nixos`: host,
`hm`: user), so a new quirk usually needs no label. A quirk no lambda reads fails the
build. When a quirk is read by another kind of entity than the one contributing (like
`sshPeers`), set `amanako.quirkKinds.<name> = ["host"]` next to its declaration.

Classes and settings keys of each kind are declared in
`modules/den/schema/<kind>/` (`amanako.entityKinds.<kind>`). When adding a class, such as
`darwin`, add it there.

## `flake.nix` is generated — do not edit it by hand

`flake.nix` is auto-generated by the `flake-file` app. To add or change a flake
input, declare it inside a module via `flake-file.inputs.<name>.url = "..."`
(and any `flake-file.nixConfig` substituters/keys). Then regenerate:

```
just fw        # alias for: nix --accept-flake-config run .#write-flake
```

`flake.nix` top comment states the same. Only edit `flake.nix` manually to fix a
typo in an input URL, after which you should re-run `just fw`. `flake.lock` is
updated by `just fupdate` and committed by CI (see below).

Declare each input **exactly once**. `flake-file` aggregates every
`flake-file.inputs.*` across all modules, and `import-tree` already loads them
all, so redeclaring the same input in several modules is redundant — it changes
nothing in the generated `flake.nix`. Pick one canonical home, ideally the aspect
that owns the integration (e.g. `inputs.nixos-raspberrypi` is declared only in
`modules/den/aspects/core/hardware/raspberry-pi/raspberry-pi.nix`). When moving
or removing a declaration, confirm with `git diff flake.nix` after `just fwrite`
that the generated flake is unchanged.

## Commands

`just` is the primary entry point. Recipes (`just --list`):

| Recipe                             | Alias | Purpose                                               |
| ---------------------------------- | ----- | ----------------------------------------------------- |
| `rebuild-switch host builder diff` | `rs`  | `nh os switch` (activate now, set default boot)       |
| `rebuild-boot host builder diff`   | `rb`  | `nh os boot` (activate after reboot)                  |
| `test host builder diff`           | `t`   | `nh os test` (activate now, no boot entry)            |
| `disko host=hostname`              | `d`   | Run disko partitioning for host                       |
| `vm host=hostname`                 |       | Build/run host VM                                     |
| `files`                            |       | Write generated files (`.sops.yaml`)                  |
| `secret name_or_path`              |       | Create or edit an encrypted secret; without one, list them |
| `anki-sync-secret user@host`       |       | Create a user's account secrets for the Anki sync server |
| `restic-secret host`               |       | Create the password a host logs in to its restic server with |
| `check-aspects path`               |       | Check that every aspect works alone, and the probes (or only those under `path`) |
| `secrets-sync`                     |       | `files` + update who can decrypt existing secrets     |
| `repl`                             | `r`   | `nix repl` on this flake                              |
| `fwrite`                           | `fw`  | Regenerate `flake.nix` from `flake-file` inputs       |
| `fupdate *inputs`                  | `fu`  | `fwrite` + `nix flake update` + `fwrite`              |
| `pull-flake branch="main"`         | `pf`  | Restore `flake.nix`/`flake.lock` from a remote branch |

`hostname` defaults to the current host (`uname -n`). The `nh` recipes take
`host`, `builder` (both default to the current host) and `diff` (`always`). A
`host` other than this one is an SSH destination passed to `--target-host` as
given (an alias, `user@host` or an address), and the configuration built is the
one named after the target's own hostname (`ssh <host> uname -n`). nh elevates
on the target with sudo unless the SSH user is root (`NH_ELEVATION_STRATEGY`
picks another program). A `builder` other than this one builds over SSH
(`--build-host`). Diffing against a remote host needs
`core.nix.nh.deploy-target` on it; until that is deployed, pass `diff=auto`.
Switch a server running Tailscale SSH through `sshd` over a non-Tailscale route
(e.g. `root@<host>-lan`): a dropped connection kills the switch after it has
stopped services and before it starts them again (see `docs/development.md`).
All `nix`/`nh` invocations pass `--accept-flake-config` because `flake.nix`
embeds `nixConfig` (experimental features, substituters, trusted keys).

Development shell: `nix-direnv` is enabled via `.envrc`
(`use_flake . --accept-flake-config`). Run `direnv allow .` to auto-load the dev
shell, or `nix develop` otherwise.

### Validation (mirrors CI)

The Woodpecker `check.yml` does exactly this — run it locally before pushing:

```
just fwrite
nix --accept-flake-config flake check -L
```

Besides evaluating every host, `flake check` runs the checks in
`modules/checks/` (build one with
`nix build -L .#checks.x86_64-linux.<name>`):

- **Collector unit tests** (`*-collector.nix`): call a collector's class lambda
  with synthetic quirk data via `mkEvalTests` (`_lib.nix`). No host is
  evaluated.
- **Probes** (`probes.nix`): what neither a real host nor `check-aspects` covers
  (aspects together, other settings, or one without those it integrates with) is
  evaluated on throwaway hosts `probe-<name>`, each in its own second
  evaluation of the flake, so they never reach real outputs. A probe
  forces the system's `drvPath` (evaluates everything, builds nothing).
  `knownFailure = "<reason>"` marks a probe expected to fail; it fails
  once the probe evaluates, so remove the marker then. They take too long for
  `flake check`, which doesn't run them: use `just check-aspects probes`.
- **`niri-config`**: builds every real user's niri config, which runs
  `niri validate` on it. The other checks only evaluate, so they miss values
  that have the right type but that niri rejects.
- **`aspect-coverage`**: every aspect must be evaluated somewhere. `check-aspects` does
  that for all but parts (`partOf`), which a real host or user or a probe has to get, and those
  listed in `ignored` with a reason. Also checks rules for aspects, such as no parametric ones.
- **`reserved-keys`**: an aspect spread over several files may set each reserved
  key (`hostSettings`, `userSettings`, `hostSecrets`, `partOf`, `entityKinds`) in
  one of them only. Den keeps the last definition and drops the others silently.

`just check-aspects [path]` evaluates every aspect as the only one of a host or user, so
one that needs another aspect without including it fails. It takes about 20
minutes for all of them, so it isn't part of `flake check`: run it for the aspects you add or
change (`just check-aspects nixvim.plugins`). Without a path it also evaluates the probes. Fix a failure with an include. Only what
the entity itself has to provide (a required setting, a filesystem) goes into
`modules/checks/_aspects-alone.nix`. An aspect that evaluates but does nothing passes.

Once the checks pass on a push, Woodpecker starts the GitHub Action, which runs
`check-aspects` and builds
`.#hosts` (every host's toplevel for the runner's architecture) on x86 and ARM64 runners and pushes the results to the `amanako`
cachix cache (`modules/packages/hosts.nix`).

## Formatting and pre-commit

`.pre-commit-config.yaml` enforces, via `pre-commit run` (or on commit):

- **alejandra** formats all `.nix` files (this is the canonical formatter —
  follow its output; do not run `nixpkgsfmt`).
- **statix** lints all `.nix` files (`statix check .`, using the pipe-operator
  capable build from nixpkgs). Fix what it reports, e.g. merge a key assigned
  three or more times into one attrset.
- **stylua** formats `.lua` (Neovim/nixvim config under
  `modules/den/aspects/dev/editors/**/lua`).
- **prettier** formats `.yml`/`.yaml`.
- **markdown-toc** rewrites `

`blocks in`\*.md` (README and docs).

- `woodpecker-cli lint` validates `.woodpecker/*.yml`.

Keep markdown TOC blocks intact so the hook can update them.

### Do not manually run the formatter

Do **not** invoke `alejandra`/`stylua`/`prettier` yourself (e.g. `nix run
nixpkgs#alejandra -- file.nix`). Formatting is enforced automatically by the
pre-commit hook on every commit, and CI re-runs it. Manually formatting risks
producing output that diverges from the hook's pinned tool versions, or leaving
partial commits that then fail CI. Just write code in a reasonable style; the
hook fixes the rest. If you want to verify formatting before committing, run
`pre-commit run --all-files` rather than calling a formatter directly.

### Do not commit

Do **not** create history: no `git commit`/`git add`-and-commit, no `jj commit`,
no amend, no push, and no PRs. Make the edits, stage files only when required
(new `.nix` files must be `git add`ed for `import-tree` to see them), and leave
committing — and any history shaping like `jj split` — to the user.

When the user does ask for commits or their messages, follow
[Commits](CONTRIBUTING.md#commits) in `CONTRIBUTING.md`, including how to choose the scope.

## Style conventions (from `docs/design.md`)

These are enforced by code review and matter for consistency:

- **Option declaration order** for each `mkOption` (where applicable):
  `type`, then `default`, `example`, `description`, `(readOnly)`. Omit `default`
  to signal the user must set the option.
- **Descriptions** are proper sentences ending with a period. Use `''...''` for
  multi-line, `"..."` for single line.
- **Prefer `inherit` over `with`**, except in simple list expressions like
  `with pkgs; [ ... ]`. One `inherit` per row. Do not use `with lib;` (including
  in package/helper lists) — bind needed helpers explicitly with
  `inherit (lib) ...;` (e.g. `inherit (lib) mkOption types;` or
  `inherit (lib) optionalAttrs optionals mkIf mkMerge;`) in a `let` close to use,
  or call them as `lib.<fn>` when only used sparingly.
- **Prefer `lib.optionalAttrs` for conditional attrset members** instead of
  excessive null checks or awkward `if ... then { ... } else { }` branches when
  merging. Compose with `//` or `lib.mergeAttrs`/`lib.recursiveUpdate` as needed
  (e.g. `base // lib.optionalAttrs cond { extra = value; }`). Do the same for
  lists with `lib.optionals` (e.g. `base ++ lib.optionals cond [ item ]`)
  instead of inline conditionals that obscure intent.
- **Use module-system conditionals where appropriate.** Prefer `lib.mkIf` (and
  `lib.mkMerge` for combining conditional fragments) for values inside NixOS/Home
  Manager/module option definitions, rather than plain `if` expressions at a
  level that prevents proper merging or evaluation semantics.
- **Prefer standard `lib`/`builtins` combinators** over ad-hoc recursion or
  imperative-style assembly: `lib.filterAttrs`, `lib.mapAttrs`,
  `lib.mapAttrs'`, `lib.mapAttrsToList`, `lib.attrNames`, `lib.attrValues`,
  `lib.genAttrs`, `lib.concatMap`, `lib.foldl'`, `lib.filter`, `lib.any`,
  `lib.all`, `lib.mergeAttrsList`, etc. Choose the combinator that expresses the
  intent directly and keeps data flow clear.
- **Reference executables via derivations, not bare names.** Prefer
  `lib.getExe pkgs.<pkg>` for a package's main binary and
  `lib.getExe' pkgs.<pkg> "<bin>"` for a non-main binary; fall back to
  `${pkgs.<pkg>}/bin/<name>` only when interpolating into a larger command
  string. This keeps binaries tracked in the closure and avoids PATH assumptions.
- **Pipe operators** (`|>`, an experimental Nix feature enabled repo-wide): use
  them when data goes through two or more steps, or through one that applies a
  function to a collection (`map`, `filter`, `concatMap`, `mapAttrs`). Use a
  plain call for conditions (`lib.optional`), yes/no questions (`lib.elem`),
  lookups (`lib.getExe`), merges, and functions that don't take the data last
  (`lib.genAttrs`).
- Declare flake-file inputs, custom class definitions, and lambda parameters
  **as close to the point of use** as possible; this keeps removal/refactor local.
- Keep aspects **static** (plain attrsets), never `aspect = {user, ...}: {...}`:
  let the class (`nixos`/`hm`), quirk or settings inside take `host`/`user`. The
  settings generator and checks can't see into a parametric aspect, and
  `aspect-coverage` fails on one. See "Static aspects" in `docs/design.md`. `lib` may be used at file scope only if the module
  takes `{lib, ...}` at file level; otherwise redeclare it in the inner lambda.
- **Derive related values; don't expose redundant options.** Prefer computing
  dependent values from a single option over separate settings that must be kept
  consistent. Example: the USB-tether device exposes one `subnet` (`10.0.0.0/24`)
  and derives both ends' addresses from it, rather than separate address
  options.
- **Don't repeat the folder in a file name**: `utilities/anki/fleet-sync.nix`, not
  `anki-fleet-sync.nix`. The folder's main file has the folder's name
  (`utilities/anki/anki.nix`), rather than `default.nix`.
- Aim for **consistent, moderate file sizes**; split a file when it becomes
  mentally heavy.

## Adding things

**New flake input:** add `flake-file.inputs.<name>.url` (+ `nixConfig`
substituters/keys if needed) in the module that uses it, then `just fw`. Declare
it in exactly one module — see "`flake.nix` is generated" above. To keep an
input on its own `nixpkgs` (e.g. a vendor cache), add it to the `--ignore` list
of the `nix-auto-follow` wrapper in `modules/den/entry-point/flake-file.nix`;
otherwise the tool floats it back to our `nixpkgs` and cache hits disappear.

**New helper function:** define it as `amanako.lib.<name>` in a module under
`modules/den/lib/` (see `default.nix` there) and read it through the
`amanako` module arg (`{amanako, ...}:` at file level). Use it in value
position only, never in `imports`. Don't add to `den.lib` (internal to den;
its `unspecified` type silently combines same-named definitions) or keep
helpers outside import-tree.

**New secret in an aspect:** sops is opt-in, so never include
`security.sops` from a service aspect. For a host service declare
`hostSecrets.<setting>` on the aspect (a reserved key, see `sys.harmonia`): the
settings generator adds a `<setting>File` setting and, only on hosts including
`security.sops`, the sops reference, and `security.host-secrets-collector` routes the
file into the option. For an
environment variable of a user service, contribute to the `userSecretEnv` quirk.
For a file a user program reads, copy `utilities.anki.web-sync`: a `<secret>File`
setting, plus `amanako.lib.mkSecretOption` and `toSopsSecret` only for users
including `security.sops`.
A secret that isn't always needed goes into a `with-<extra>` aspect named after what
it brings (`security.tailscale.with-authkey`), never after sops. See
`docs/sops-secrets.md`.

**New generated file:** set `perSystem.files.file."<path>".text` and write it with
`just files`; a flake check fails while the committed copy is stale. `.sops.yaml`
is generated this way from public keys, so never edit it by hand.

**What an aspect needs:** include every aspect it can't work without, even its
own parent: one that others include too, or in a circle, is fine. For the extras of another
aspect, ask whether it is included instead (`docs/integrations.md`).

**Name of a subaspect:** a plain name for one of a kind (`vscodium.cpp`), `with-<extra>`
for a one-off addition to its parent (`limine.with-secure-boot`). See "Naming
subaspects" in `docs/design.md`.

**Repeated includes:** don't list an aspect next to one whose path shows that it brings it
(its parent, a namespace's `entry`, a member of a listed `._`). Hosts and users get a
warning (`basic.redundant-includes-checker`), other aspects fail `aspect-coverage`.

**New aspect:** create `modules/den/aspects/<group>/<name>.nix` (or a subfolder
with `default.nix`) setting `den.aspects.<group>.<name> = { includes, nixos?, hm?,
hostSettings?/userSettings?, quirks..., description? }`. Then add it to the
relevant `includes` (a host/user aspect or parent aspect).

**New host:** optionally generate a hardware report with `sudo just facter <host>`
(see `docs/new-machine.md`) and include `core.hardware.facter`
instead of hand-writing GPUs, kernel modules and microcode. Then add
`modules/hosts/<host>/entry/<host>.nix` with
`den.hosts.x86_64-linux.<host> = { settings = { ... }; }`, with
`basic.machine.type` (only a laptop with a facter report can leave it out), and (optionally)
`modules/hosts/<host>/aspect/<host>.nix` for its aspect includes. Set
`repoRoot` (or rely on a primary user's `repoRoot`).

**New user:** add `modules/users/<user>/entry/<user>.nix` with
`den.hosts.x86_64-linux.<host>.users.<user> = { isPrimaryUser, preferences,
settings = {...} }`; optionally an `aspect/<user>.nix`. `repoRoot` is optional
and inherits `host.repoRoot` (both may be null); it is read-only unless
`isPrimaryUser = true`.

Subaspects are reachable by appending `.`, e.g.
`den.aspects.<user>._` includes all of that user's direct subaspects
(in `modules/users/<user>/aspect/<user>.nix`).

## Important gotchas

- **Files must be `git add`ed.** `import-tree` ignores untracked files, so a new
  `.nix` module that isn't staged will not be loaded, producing confusing
  "option not found" or silently missing config.
- **Reference executables via `pkgs`, never as bare strings.** Writing a
  hardcoded binary name like `on-click = "waybar"` fails because the name is
  not on `PATH` at evaluation/activation time (it resolves to nothing, so the
  command silently does nothing). Prefer `lib.getExe pkgs.<pkg>` for the
  package's main binary and `lib.getExe' pkgs.<pkg> "<bin>"` for a non-main
  binary; fall back to `${pkgs.<pkg>}/bin/<name>` only when building a longer
  command string. Avoid putting a package in `home.packages` just so a bare
  binary name resolves — interpolate the derivation instead so it's tracked in
  the closure and always available. See
  `modules/den/aspects/ui/bars/waybar/waybar.nix` (`wttrbar`, `brightnessctl`,
  `btop`, `libnotify`, `bluetui`, `wifitui` all referenced via
  `lib.getExe`/`lib.getExe'`).
- **Always pass `--accept-flake-config`** (or rely on the dev shell). The
  embedded `nixConfig` enables pipe-operators and trusted binary caches
  (`amanako.cachix.org`, `nix-community`, `noctalia`, `niri`, `chaotic`, ...).
  Without it, evaluation fails or re-downloads everything.
- **Pipe operators and curried `lib` functions don't mix.** `x |> lib.mapAttrs'
  f` parses as `(lib.mapAttrs' f) x` *only* when `f` is fully applied; writing
  `x |> (attrs: lib.mapAttrs' f attrs)` leaves a **partially-applied function**
  as the pipeline result and fails with `expected a set but found a function`.
  When a `lib` higher-
  order function needs both a fn and the attrset, pipe into a lambda that fully
  applies it and returns the *result*, e.g.
  `secretEnv |> lib.mapAttrsToList (k: v: ...) |> builtins.listToAttrs`, or
  simply build the attrset in a `let` instead of forcing it through `|>`.
- **`|>` binds more loosely than `==`, `&&`, `//` and function application.**
  `x |> lib.hasAttr "a" && b` is `x |> (lib.hasAttr "a" && b)`;
  `x |> lib.recursiveUpdate {...} // {...}` merges a *function* with an
  attrset; `lib.mkIf a == null null` calls `null`. Parenthesise the argument
  (`lib.recursiveUpdate ({...} // {...})`) or avoid the pipe
  (`config.programs.x.enable or false`).
- **Never read `inputs.self.nixosConfigurations.${host.name}` from an
  aspect.** It reaches into the finished output of the host being defined:
  it only works for hosts that are real flake outputs (not probes) and risks
  infinite recursion. Inside a `nixos` lambda use `config`; for option
  declarations keep the option static and validate against `config` with an
  assertion.
- **An option's shape can't depend on another option's value.** Adding or
  omitting `default` based on `cfg.x` recurses infinitely (declarations are
  needed before any value), and `mkIf` inside `default` is not processed (the
  raw `mkIf` attrset reaches the type check). For "required when X is set",
  default to `null` and assert in the class lambda.
- **Unmaintained namespaces are pinned** (dms, its plugin inputs, noctalia,
  noctalia-shell) to a revision the probes validate. They still follow our
  `nixpkgs` and home-manager, so the probes keep catching drift there. To bump
  one, change the revision in its `flake-file` URL, then run `just fw`,
  `nix --accept-flake-config flake lock` and `just fw` again (the second run
  re-applies nix-auto-follow to the new lock entries), and fix what its probe
  reports.
- **`flake.nix`/`flake.lock` are committed and CI-gated.** CI regenerates
  `flake.nix` via `write-flake` and runs `nix flake check -L` on `main`/`dev`.
  A Woodpecker cron (every 2nd Sunday) bumps `flake.lock` into a dated
  `flake-lock-update/YYYY-MM-DD_HH-MM` branch and opens a PR into `dev` whose
  body tables the changed direct inputs (`scripts/flake-lock-diff.jq`).
  Integrate it manually (e.g. by fast-forwarding `dev` to it). Don't
  hand-edit `flake.lock` except via `just fupdate`.
- **Vendor-pinned kernels may predate our module tooling.** Keeping a vendor
  input on its own `nixpkgs` (e.g. `nixos-raspberrypi` → nixos-26.05) preserves
  its cache hits, but its kernel/module outputs can be older than our nixpkgs.
  Nixpkgs ≥26.11's `aggregateModules` unconditionally copies `modules.cer`,
  which a 26.05 kernel does not produce, so `system.modulesTree` fails with
  `cp: cannot stat .../modules.cer`. Override `aggregateModules` in the vendor
  aspect with the vendor's matching package set
  (`inputs.<vendor>.legacyPackages.${final.stdenv.hostPlatform.system}.aggregateModules`)
  instead of patching or rebuilding the kernel. See
  `modules/den/aspects/core/hardware/raspberry-pi/raspberry-pi.nix`.
- **The disko image-builder VM is not the target system.** It runs
  `vmTools.runInLinuxVM`, so it needs a bootable build-platform kernel and its
  full module set; a target/vendor kernel can leave the VM without modules its
  initrd expects (the RPi kernel's `CONFIG_PCI_HOST_GENERIC=m` is not loaded by
  the builder VM's initrd, so the VM may see no virtio PCI devices).
  `core.disks.image-builder` therefore uses the generic, cached kernel for it on
  every host; only the image contents use the host's own.
  `runInLinuxVM` also declares `requiredSystemFeatures = [ "kvm" ]`: on a
  runner without `/dev/kvm`, either advertise `kvm` in `system-features` (qemu
  then falls back to TCG, slowly) or build on a KVM-capable host.
- **`repoRoot` is optional and nullable.** Both `host.repoRoot` and
  `user.repoRoot` default to `null`; a user's value inherits the host's and is
  read-only unless the user is primary. Aspects that interpolate repo paths
  (e.g. nh, neovim, sops, noctalia) still need it, so set it on the host or a
  primary user when they are included.
- **nixpkgs tracks `nixos-unstable`.** Expect frequent upstream churn; flake
  bumps land on `dev` first.
- This config targets impermanence (tmpfs root) with persistent dirs collected
  via the `persistHost`/`persistUser` quirks. To keep a file/dir across reboots,
  add it to the relevant quirk (see `docs/impermanence.md`), not by editing the module
  system directly.
- **Inclusion is the opt-in mechanism; do not add `enable` toggles.** Per
  `docs/design.md`, including an aspect means opt-in and not-including means
  opt-out. Configure variation through `hostSettings`/`userSettings`, never a
  boolean `enable` guard (see `modules/den/aspects/security/sops.nix` for the
  pattern). This applies to device hardware features too: give an includable
  feature its own aspect (e.g. `core.hardware.raspberry-pi.usb-gadget-ether-device`) instead of
  an `enableUsbGadget` boolean buried in a broad `hostSettings` bag like
  `core.hardware.raspberry-pi`.
- **Claim the ports an aspect makes something listen on** in the `ports` quirk
  (`scope` `local`, `tailnet` or `any`); `basic.ports-collector` fails the
  build on overlapping claims, and counts every port open in
  `config.networking.firewall` as an `any` claim, so don't claim those twice.
  A service's base aspect owns its listener (`amanako.lib.listenOptions`,
  `listenClaim`, `listenFirewall`); exposures only point at it with
  `listener = ...` and never set or claim the service's address or port. Don't add `networking.firewall.interfaces.tailscale0`
  rules: tailscaled accepts everything on `tailscale0` before the NixOS
  firewall. Open ports only for direct LAN or internet clients, preferably with
  the service module's own option. See `docs/networking.md`.
- **A service that needs the right time** (it stores timestamps, or downloads over
  HTTPS at boot) goes into the `needsCorrectClock` quirk. Don't order it after
  `time-sync.target` by hand: that target only waits with
  `basic.clock-sync-collector`.
- **Share values between hosts through a quirk and `pipe.collectAll`, never by
  naming a host.** Settings are per-entity, so when one host needs another's
  value (a tether's MAC and subnet, an address to SSH to), the owning aspect
  publishes a typed record into a quirk and the consumer includes a policy that
  pulls it from the fleet with `pipe.collectAll ({host, ...}: true)` (which also
  crosses systems) plus `pipe.withProvenance`. Each record then arrives as
  `{value; source;}`, with `source.host` the publishing host: filter out your
  own host and read the source host's settings from it. Keep the value on one
  side only, and assert when the records are ambiguous (zero, several, or a
  repeated key) instead of taking the first. See `usbTethers`
  (`core.hardware.raspberry-pi.usb-gadget-ether-device` → `-host`) and `sshPeers`
  (`security.ssh.with-peers`). Never write `den.hosts.<system>.<name>`: it breaks
  for every other fleet and hides the dependency.
- **Quirk data is always a *list* of per-aspect contributions**
  Den's pipe assembly passes quirk data to collectors as a flat list
  where each element is what a single aspect emitted. Accessing like
  `quirkData.someKey or []` silently yields `[]` because a list has no named
  attributes. Always iterate with `lib.concatMap (entry: entry.someKey or [])`
  — the same pattern used by every existing collector (`persist-user-collector`,
  `niri.settings-collector`, `conflicts-collector`). See
  `modules/den/aspects/basic/conflicts-collector.nix` for a corrected example.
- **Never overlay a scope-arg-colliding attribute onto the top-level package set.**
  `callPackage` auto-fills arguments from the enclosing `pkgs` scope, and
  nixpkgs keeps a self-referential `pkgs` attribute there (assembled by
  `pkgs/development/interpreters/python/passthrufun.nix`, among others). An
  overlay that injects a bare attr whose name collides with such a scope
  argument silently retargets every internal consumer — e.g. adding
  `pkgs.pkgs = <other nixpkgs import>` makes the *entire* `python313Packages`
  set resolve `pkgs` from the other channel, mixing channels inside one
  package set until something asserts (seen as `python3.13-protobuf` failing
  its protoc-version assertion on a host whose `defaultChannel` is
  `nixpkgs-stable`). This is why `modules/den/aspects/basic/channel-collector.nix`
  exposes secondary channels as `pkgs.<channel>` using raw flake input names
  (`nixpkgs-stable` can never be a function parameter because of the dash, and
  `nixpkgs` is not used as a package-set scope argument anywhere); if you ever
  need to expose more from an overlay, pick a name no `callPackage` argument
  uses (grepping the relevant nixpkgs trees for `, <name>,` declarations is a
  decent smoke test).
- Primary development branch is **`dev`**; `main` is "stable". README's `old`
  branch holds the pre-den config for reference only.

## Useful references

- `docs/` — `design.md` (decisions/conventions), `development.md` (dev workflow),
  `usage.md` (structure, guide list), `new-machine.md` (installing), `tips.md` (practical notes), `included.md`.
- `README.md` — structure overview, branches, binary cache.
- Upstream: den framework <https://den.denful.dev> and its discussions/issues for
  framework-specific questions; use `nix repl` / den's debug guide when an aspect
  resolves unexpectedly.
- Feature-specific quirks/usage are often documented inline in the aspect folder
  (e.g. `modules/den/aspects/core/boot/limine/setup-for-existing-installations.md`).
