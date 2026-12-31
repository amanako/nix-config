# Design

Outline some decisions and choices made during development for anyone willing to extend the project or make corrections.

<!-- toc -->

- [Project Overview](#project-overview)
  * [File Organization](#file-organization)
  * [Aspect Inclusion](#aspect-inclusion)
  * [Quirks as Top Priority](#quirks-as-top-priority)
  * [Sharing values between hosts](#sharing-values-between-hosts)
  * [Scope-paired quirks and the conflicts pattern](#scope-paired-quirks-and-the-conflicts-pattern)
  * [Static aspects](#static-aspects)
  * [Naming subaspects](#naming-subaspects)
  * [Settings namespace](#settings-namespace)
  * [A service owns its listener](#a-service-owns-its-listener)
  * [Documentation](#documentation)
  * [Leveraging Den Capabilities](#leveraging-den-capabilities)
  * [Specific Practices](#specific-practices)
- [Goals](#goals)

<!-- tocstop -->

## Project Overview

- **Framework:** [denful/den][den] — built with **[SoC]** in mind

### File Organization

- **Manageable size:**
  - Aim for files of consistent size - not small and scattered, not too large to get lost in complicated code
  - Exceptions are files made for a single purpose which don't gain that much by being divided or conjoined
  - Split into composable parts when a file gets out of control or mentally heavy
- **File names:**
  - Don't repeat the folder's name: `utilities/anki/fleet-sync.nix`, not `anki-fleet-sync.nix`
  - The folder's main file has the folder's name: `utilities/anki/anki.nix`. Avoid `default.nix`, with few exceptions

### Aspect Inclusion

- **Primary focus:** Including aspects should mean opt-in, not including / excluding should mean opt-out
- **Fine‑grained control:** Optional manual overrides / special cases handled with host and user schema options
  Ideally existing aspects should not be touched, only new ones made to override/build upon them.

### Quirks as Top Priority

Since general flow of building config relates to data, one might think that custom classes can prove to be amazing with guards logic and so on.
However upon some discussion I came to realize quirks overpower them with simplicity and versatility and should be considered first and foremost
in situations where multiple aspects contribute to some result(which is usually assembled by some collector aspect).

Conversation leading to this conclusion can be found [here](https://github.com/denful/den/discussions/590).

### Sharing values between hosts

A collector normally sees only its own host's or user's contributions. When one
host needs another's value, the owning aspect publishes it in a quirk and the
consuming aspect includes a policy that gathers the quirk from every host:

```nix
# modules/den/policies/binary-caches.nix
den.policies.collect-binary-caches = {host, ...}: let
  inherit (den.lib.policy) pipe;
in [
  (pipe.from "binaryCaches" [
    (pipe.collectAll ({host, ...}: true))
    pipe.withProvenance
  ])
];
```

- `collectAll` also crosses systems (x86_64 and aarch64). Keep `{host, ...}` in
  its predicate even though `host` is unused: den uses the argument names to
  select the scopes.
- `withProvenance` turns each record into `{value, source}`. Use
  `source.host.name` to skip your own host.
- Decide what no records, several records or a repeated key mean, and assert
  where the answer is ambiguous.

`sys.harmonia` (publisher) with `core.nix.fleet-caches` (consumer) is the
shortest example. `usbTethers` and `sshPeers` work the same way. Don't name a
host from an aspect (`den.hosts.<system>.<name>`): that breaks in any other
fleet.

### Scope-paired quirks and the conflicts pattern

Some data channels only make sense for one scope, and one `den.quirks.*` name
gets ambiguous when the same idea must serve both host and user. The `conflicts`
quirk is therefore split into `hostConflicts` (folded in the `nixos` lambda of
`den.aspects.basic.conflicts-collector`) and `userConflicts` (folded in its `hm`
lambda). This lets host-scope assertions (e.g. `security.sops`) use the
same pattern as user-scope ones instead of inline NixOS `assertions`.

Conflict entries follow a fixed contract:

- A contribution is a **list** of `{ subject, target, assertion, message }`
  attrs; the collector flattens all contributions with `lib.concatLists`. Return
  `lib.optional ... [ entry ]` (a list) for conditional entries — a bare
  attrset silently yields nothing.
- `subject` / `target` name the conflicting aspects for diagnostics; `assertion`
  is the boolean to enforce; `message` explains the fix.
- Entries may be functions taking `{host, ...}` / `{config, ...}` to read
  settings; `resolve` injects `config` for lambdas that declare it.
- To check whether a host includes an aspect itself, always use
  `amanako.lib.includesAspect {inherit host;} den.aspects.<path>`, not
  `host.hasAspect` / `user.hasAspect`, which are scope-projected, or probing
  the settings tree (see `AGENTS.md`).

### Static aspects

An aspect is always a plain attrset. Where it needs the `host` or `user`, the
class, quirk or settings inside it takes them, not the aspect:

```nix
# Don't
den.aspects.example = {user, ...}: {
  persistUser.directories = [".config/${user.userName}"];
  hm.programs.example.name = user.userName;
};

# Do
den.aspects.example = {
  persistUser = {user, ...}: {
    directories = [".config/${user.userName}"];
  };

  hm = {user, ...}: {
    programs.example.name = user.userName;
  };
};
```

What a parametric aspect contains is only known once den calls it for an entity,
so nothing that walks the aspect tree can see it: its `userSettings` /
`hostSettings` never become options, and the checks skip it. The
`aspect-coverage` check fails on them.

When several of these functions need the same value, put a helper taking the
entity in a file-level `let`, like `prefersZen` in `zen-browser.entry`.

Including something only for some hosts or users is a different matter: keep the
aspect static and wrap the entry of `includes` in `den.lib.policy.when`, as
`dev.shells` does for its fallback shell.

### Naming subaspects

A subaspect includes its parent, so its name should tell someone reading only
that line of `includes` what they get. To pick one, finish the sentence
"`<child>` is one of `<parent>`'s ...":

- **There is a natural word, and more could join:** use a plain name.
  `vscodium.cpp` is one of its languages, `flatpaks.sober` one of its apps,
  `fcitx5.mozc` one of its input methods.
- **Only "extras", "features" or "options" fits:** use `with-<extra>`, as in
  `limine.with-secure-boot` or `masm.with-debugger`. `masm.debugger` would read as
  only a debugger.
- **It is never useful without the parent, and always there with it:** it isn't a
  choice. Merge it into the parent, or mark it `partOf`.

When in doubt, use `with-`: at worst it is wordy, while a plain name can hide the
parent.

Name what the aspect brings, not how: `tailscale.with-authkey`, not `authkey-sops`,
since the key can also come from a file of your own.

As the name tells that the parent comes along, `includes` don't list both. For a host
or user, `basic.redundant-includes-checker` warns about includes that repeat what
another one visibly brings; for any other aspect, the `aspect-coverage` check fails:

- **a parent:** `masm` next to `masm.with-debugger`, or `vscodium` next to `vscodium.cpp`,
- **a namespace's `entry`** next to any other aspect of it bringing it,
- **a member of a group:** `dev.tools.git` next to `dev.tools._`,
- **the same aspect twice.**

An include is only reported when the path shows that it comes along. kintoru lists
`sys.prometheus` although `sys.tailscale-exposure.grafana` brings it too: that name
doesn't mention Prometheus, so listing it tells the reader something.

### Settings namespace

Aspects expose typed, per-entity options through `userSettings` / `hostSettings`
(reserved keys). den auto-generates a `settings` submodule mirroring the aspect
tree, pruned to what the entity includes. Declaration is decoupled from
consumption: an aspect may declare settings that a _different_ aspect reads by
attrpath. This is distinct from quirks, which fold fragments from many aspects
into one result. The generator is adapted from sini's
[Typed per-aspect settings in Den](https://gist.github.com/sini/c67ccc0d38983e6636ba408e042e36be)
how-to; see [settings.md](settings.md).

### A service owns its listener

A service's base aspect (`sys.forgejo`, `sys.grafana`, `sys.pi-hole`, ...)
decides where the service listens: a `listenAddress` and `listenPort` setting
(`amanako.lib.listenOptions`), defaulting to loopback. It claims that port in
the `ports` quirk, `local` on loopback and `any` otherwise, and opens it in the
firewall when the address isn't loopback, since it is then reached directly.
An exposure (`sys.tailscale-exposure.*`, `sys.cloudflared.*`) only points at
the listener (`listener = {host, ...}: amanako.lib.listenerOf ...`) and owns
what faces outward: its own port, domain, root URL or tunnel. It doesn't set
the service's address or port, and doesn't claim them.

Considered and rejected:

- **Exposures attach the listener**, keeping the base aspect to setup only.
  A base aspect is never inert: its NixOS module listens on its own defaults
  (Forgejo on every address, port 3000). Direct access would then need an
  exposure of its own that rebinds the listener, and the port claim couldn't
  follow that rebinding, because contributions can't read `config` or each
  other.
- **Unix sockets only**, so a base aspect has no port at all. Only some
  services support it (Forgejo, Grafana), so it could at most complement this
  rule.

Two exposures of one service that both configure it (Forgejo's domain and root
URL) assert against each other in `hostConflicts` instead of relying on the
module system's "defined multiple times". See [networking.md](networking.md).

### Documentation

- Includes **tips & tricks** gathered from real‑world & personal usage
- Intended to help fellow Nix users starting with the framework (myself included), with room for future improvements

### Leveraging Den Capabilities

- Choosing the **best tool** for each task after thoughtful consideration

### Specific Practices

- Declare **[flake-file]** inputs, **[custom classes][custom-classes]**, lambda parameters etc., **as close to the point of use** as possible
- This makes removal or refactoring straightforward
- **Use [pipe-operators] where data is processed**, for clearer intentions and similarities with other functional
  languages: when it goes through two or more steps, or through one that applies a function to a collection (`map`,
  `filter`, `concatMap`, `mapAttrs`, ...).

  ```nix
  users |> lib.attrValues |> map (user: user.userName)
  names |> map (name: "${name}.service")
  ```

  Use a plain call for:
  - conditions, so that they are read first: `lib.optional (file != null) package`
  - yes/no questions: `lib.elem name names`
  - looking something up: `lib.getExe pkgs.hello`
  - merges, where a pipe changes which side wins (see below). Only overrides on top of a long literal of defaults read
    better piped: `overrides |> lib.recursiveUpdate {...}`
  - functions that don't take the data last: `lib.genAttrs names (name: ...)`

  `|>` binds more loosely than `++`, `//`, `==` and `&&`, so put parentheses around a pipe inside a larger expression:
  `["x"] ++ (names |> map f)`. Without them, `f` is applied to `"x"` too.
- **`lib.mergeAttrs` is curried and right-biased toward the piped value:**
  `x |> lib.mergeAttrs y` is `y // x`, so the piped operand wins. Use
  `lib.mergeAttrsList` when folding a list (later wins). Wrap non-piped
  arguments in parens, e.g. `x |> lib.mergeAttrs (lib.optionalAttrs cond {...})`,
  to keep application total.
- **Verify NixOS `assertions` by forcing the booleans, not the messages.**
  `builtins.filter (a: !a.assertion)` is safe; forcing `message` can trip
  unrelated lazy-evaluation errors (e.g. the `fileSystems'` cycle in nixpkgs).
- Declare [shorthand for homeManager class to use instead](../modules/den/policies/hm-shorthand.nix) (Inspiration: https://github.com/sini/nix-config)

- Prefer using [inherit] over [with], expect in basic list expressions such as `with pkgs`.
  If there are multiple expressions you want to inherit assign one per row.
- Use [inherit] to either avoid repetition or shorten long names (such as `cfg` attribute used with aspect settings).
  Also if , as an example, you want to use `inherit (lib) mkOption` to avoid rewriting `lib` every time,
  you may as well inherit other `lib` attrset values you use, for the sake of consistency.
- When declaring options, follow this order, for each item where applicable (marked in parentheses) and prioritizing examples:
  1. type
  2. (default)
  3. (example)
  4. (description)
  5. (readOnly)
- Leave out default to signal the user an option should be set
- Write `description` as a proper sentence ending with a period (`.`). Use `''...''` for multi‑line text and `"..."` for a single line
- **Make aspects themselves static(plain attrset)** and configure **lambda in shorter scope**, for `nixos` or `hm` classes
  (see [Static aspects](#static-aspects)).<br>
  One exception to this "shorter scope" is `lib` which can be used in file scope if den needs it (that is module taking in lambda `{ lib, ...}` at file level).
  If this is the case, redeclartion of `{lib, ...}` within shorter scopes is redundant.

Other specifics can be figured out by looking at individual files (i.e. modules).

## Goals

- [TUI] experience
- Keyboard-driven
- Single theme spread across whole configuration: currently [gruvbox] but this may change
- **Light gaming** , I use it primarily for [VNs][vn]

[custom-classes]: https://den.denful.dev/guides/custom-classes
[den]: https://den.denful.dev
[flake-file]: https://github.com/denful/flake-file
[gruvbox]: https://duckduckgo.com/?q=gruvbox&iar=images&t=ffab
[inherit]: https://nix.dev/tutorials/nix-language.html#inherit
[pipe-operators]: https://nix.dev/manual/nix/latest/development/experimental-features.html?highlight=pipe#pipe-operators
[soc]: https://en.wikipedia.org/wiki/Separation_of_concerns
[tui]: https://en.wikipedia.org/wiki/Text-based_user_interface
[vn]: https://en.wikipedia.org/wiki/Visual_novel
[with]: https://nix.dev/tutorials/nix-language.html#with
