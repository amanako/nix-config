# Package channels (`defaultChannel` and `packageChannels`)

Hosts and aspects can mix multiple `nixpkgs` inputs (for example `nixpkgs`
unstable alongside `nixpkgs-stable`). Channel names everywhere match the flake
input names (`inputs.nixpkgs*`).

<!-- toc -->

- [Host `defaultChannel`](#host-defaultchannel)
- [Pinning individual packages (`packageChannels` / `userPackageChannels`)](#pinning-individual-packages-packagechannels--userpackagechannels)
- [Using `pkgs..` directly](#using-pkgs-directly)
- [Adding another nixpkgs channel](#adding-another-nixpkgs-channel)
- [Caveats](#caveats)

<!-- tocstop -->

## Host `defaultChannel`

`host.defaultChannel` (`modules/den/schema/host/base.nix`) selects which
`nixpkgs*` flake input builds the host's system and its Home Manager modules
(`"nixpkgs"` by default):

```nix
# modules/hosts/<host>/entry/<host>.nix
den.hosts.aarch64-linux.<host> = {
  defaultChannel = "nixpkgs-stable";
  # ...
};
```

Home Manager is pulled from the matching `home-manager*` input (for example
`nixpkgs-stable` → `home-manager-stable`).

## Pinning individual packages (`packageChannels` / `userPackageChannels`)

`den.aspects.basic.channel-collector` (host) and
`den.aspects.basic.channel-user-collector` (user) expose the `packageChannels`
and `userPackageChannels` quirks (`modules/den/quirks/package-channel/package-channel.nix`):

```nix
# Host aspect: replace pkgs.forgejo with the package from `nixpkgs`
packageChannels.forgejo = "nixpkgs";

# User aspect: replace pkgs.anki with the package from `nixpkgs-stable`
userPackageChannels.anki = "nixpkgs-stable";
```

This adds a `nixpkgs.overlays` entry that swaps those attribute names in `pkgs`
when the requested channel differs from `host.defaultChannel`. If two aspects
pin the same package to different channels, the collector emits an evaluation
warning and the later contribution wins; an unknown channel name fails an
assertion.

## Using `pkgs.<channel>.<pkg>` directly

Every non-default `nixpkgs*` flake input is also exposed as a namespace on
`pkgs` (for example `pkgs.nixpkgs-stable.<pkg>` or `pkgs.nixpkgs.<pkg>`
depending on `host.defaultChannel`), instantiated with the same `system` and
`nixpkgs.config`:

```nix
hm = {pkgs, ...}: {
  home.packages = [pkgs.nixpkgs-stable.anki];
};
```

## Adding another nixpkgs channel

1. Declare both `flake-file.inputs.nixpkgs-<tag>.url` and the matching
   `flake-file.inputs.home-manager-<tag>.url` in a module (for example
   `modules/den/entry-point/flake-file.nix`).
2. Regenerate `flake.nix` with `just fw`.
3. Reference `"nixpkgs-<tag>"` in `host.defaultChannel`, `packageChannels`,
   `userPackageChannels`, or `pkgs.nixpkgs-<tag>`.

## Caveats

- **Only `nixpkgs`-prefixed inputs are discovered.** Non-nixpkgs overlays
  (`chaotic`, `neovim-nightly-overlay`, `llm-agents`) are normal flake inputs,
  not channel names.
- **Keep channel-pinned overrides minimal.** Every swapped top-level `pkgs`
  attribute replaces that package across the entity's `pkgs` set; use
  `pkgs.<channel>.<pkg>` directly when you only want it in one place without
  affecting dependents.
