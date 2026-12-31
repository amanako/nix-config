# Using aspects

Everything under [`modules/den/aspects`](../modules/den/aspects) is included,
configured and overridden the same way, explained here once. Pages next to an aspect
cover only what is particular to it: steps outside the config, choices that need
explaining and surprises. [included.md](included.md) lists what there is.

<!-- toc -->

- [Including an aspect](#including-an-aspect)
  * [Host or user?](#host-or-user)
  * [Subaspects and namespaces](#subaspects-and-namespaces)
- [Finding and setting its settings](#finding-and-setting-its-settings)
- [Changing what has no setting](#changing-what-has-no-setting)
- [Keeping more files across reboots](#keeping-more-files-across-reboots)
- [Opting out of what a host sends its users](#opting-out-of-what-a-host-sends-its-users)
- [Applying the change](#applying-the-change)
- [Removing an aspect](#removing-an-aspect)

<!-- tocstop -->

## Including an aspect

Including is the only switch; there are no `enable` options. Add the aspect to
`includes` in a host's or user's `aspect` file:

```nix
# modules/users/<user>/aspect/<user>.nix (hosts: modules/hosts/<host>/aspect/<host>.nix)
{den, ...}: {
  den.aspects.<user>.includes = [
    den.aspects.dev.terminal.kitty
  ];
}
```

An aspect's path mostly follows its folder; the `den.aspects.<path>` line in its file is
what counts.

### Host or user?

Look at what the aspect's file sets:

| It sets | Include it on |
|---|---|
| `nixos`, `hostSettings`, `persistHost` | the host |
| `hm`, `userSettings`, `persistUser` | the user |
| both `nixos` and `hm` (`security.sops`, `security.ssh`) | each one that needs its half |
| `provides.to-hosts` | the user; it brings the host part along |
| `provides.to-users` | the host; it brings the user part along |

A host's aspects don't reach its users, nor a user's its host, except through those two
`provides`. Including an aspect on the wrong side fails the build; if only half of it
would apply, you get a warning.

### Subaspects and namespaces

- `den.aspects.<path>._` includes all direct subaspects of `<path>`, but not `<path>`.
- An aspect includes what it can't work without, often its parent: `sys.forgejo.with-ssh` brings
  `sys.forgejo`. What it only works better with is left to you, see [integrations.md](integrations.md).
- Don't list an aspect next to one below it that brings it: `sys.forgejo.with-ssh` is enough.
  A warning tells you which includes to remove. When you later remove the subaspect but want to keep
  its parent, list the parent instead.
- Collectors and other internal parts (`partOf`) come with the aspect they belong to. Including one
  alone fails the build and tells you what to include instead.
- niri, nixvim, zen-browser, noctalia, noctalia-shell and dms are namespaces: they aren't under
  `den.aspects`, but arguments of their own. Any of their aspects brings `<name>.entry`, which
  installs the program. `<name>.full`, where there is one, includes them all:

```nix
{niri, ...}: {
  den.aspects.<user>.includes = [niri.full];
}
```

## Finding and setting its settings

An aspect's options, with their defaults and descriptions, are in its `.nix` file
under `hostSettings` or `userSettings`. Set them in the `entry` file, at the aspect's own path:

```nix
# modules/users/<user>/entry/<user>.nix
den.hosts.<architecture>.<host>.users.<user> = {
  # userSettings of den.aspects.dev.terminal.kitty
  settings.dev.terminal.kitty.fontOptions.fontSize = 12;
};

# modules/hosts/<host>/entry/<host>.nix
den.hosts.<architecture>.<host> = {
  # hostSettings of den.aspects.core.disks.swap
  settings.core.disks.swap.size = "16G";
};
```

Namespaces are the same without `den.aspects`: `settings.niri.mirror.targetOutput`.

Settings exist only while the aspect is included. Setting them without it fails with
"`settings.…` is set, but … isn't included there": include the aspect, or check that it isn't
included on the other side.
[settings.md](settings.md) explains how this works.

## Changing what has no setting

Set the NixOS or Home Manager option yourself, in your own aspect:

```nix
den.aspects.<host>.nixos.services.openssh.ports = [2222];
den.aspects.<user>.hm.programs.kitty.settings.window_padding_width = lib.mkForce 0;
```

Aspects that several others contribute to collect their configuration in a quirk, such as
`niriSettings`, `zenProfileSettings` or `stylixNixOSSettings`. Contribute to it from your aspect:

```nix
den.aspects.<user>.niriSettings.input = {
  touchpad.natural-scroll = true;           # not set anywhere else
  mouse.accel-speed = lib.mkForce 0.0;      # replaces the aspect's value
};
```

In both cases lists add up, and a second, different value for the same option fails
the build. `lib.mkForce` makes yours win. Values the aspect wrapped in `lib.mkDefault` give way
without it.

## Keeping more files across reboots

On hosts with [impermanence](impermanence.md), aspects already persist what their own
software needs. Add other paths in your own aspect:

```nix
den.aspects.<host>.persistHost.directories = ["/var/lib/my-service"];
den.aspects.<user>.persistUser.directories = ["Documents"]; # relative to $HOME
```

## Opting out of what a host sends its users

```nix
den.aspects.<user>.excludes = [den.aspects.extra.stylix];
```

## Applying the change

1. `git add` new files. Nix doesn't see untracked ones, and doesn't say so.
2. If the aspect needs a secret, the build prints the command that creates it. See
   [sops-secrets.md](sops-secrets.md).
3. Aspects that link to or read files in your checkout need `repoRoot` set on the host or on a
   primary user.
4. `just rs` applies it now, `just rb` on the next boot.
5. Read the aspect's page, if it has one, for steps outside the config.

## Removing an aspect

Removing it from `includes` removes its configuration and its settings, so also delete them
from the `entry` file. State stays behind: persisted directories below the host's
`persistenceDir`, and anything set up outside the config, such as a device in the Tailscale
admin console.
