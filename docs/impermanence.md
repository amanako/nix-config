# Impermanence

The repository targets an ephemeral root: on every boot the btrfs root
subvolume can be replaced by a fresh one, and only paths explicitly listed in
the persistence quirks survive. This keeps the system reproducible and makes
configuration drift (and accidental state) disappear after a reboot.

Most of the logic lives under `modules/den/aspects/core/impermanence/`.

<!-- toc -->

- [Overview](#overview)
- [Persisting paths (`persistHost` / `persistUser`)](#persisting-paths-persisthost--persistuser)
  * [Host paths](#host-paths)
  * [User paths](#user-paths)
- [Enabling impermanence on a host](#enabling-impermanence-on-a-host)
- [Rolling root (`core.impermanence.btrfs`)](#rolling-root-coreimpermanencebtrfs)
- [Pruning archived roots](#pruning-archived-roots)
- [Migrating existing state (`just migrate`)](#migrating-existing-state-just-migrate)
- [Interaction with sops](#interaction-with-sops)
- [Caveats](#caveats)

<!-- tocstop -->

## Overview

`den.aspects.core.impermanence` imports the upstream
[impermanence] module and declares the persistent subvolume. It exposes two
host settings:

- `core.impermanence.persistenceDir`: the btrfs subvolume and mountpoint holding
  persistent state.
- `core.impermanence.mountHomeDir`: whether `/home` is kept as a whole (below).

The aspect also seeds a small set of paths that must survive reboots even on an
otherwise ephemeral system (`/var/lib/nixos`, sudo lecture timestamps, systemd
timer state, and `/etc/machine-id`).

The aspect needs a root that is reset at every boot, and asks the host's
aspects whether it is, through the `rootReset` quirk. A backend resetting it
(`core.impermanence.btrfs`, see [Rolling root](#rolling-root-coreimpermanencebtrfs))
reports so, and a layout that can't be reset (`core.disks.root-ext4`) reports
why. The build fails with that reason, when no aspect resets the root, or when
two do. See [disks.md](disks.md) for the disk layout itself.

`mountHomeDir` changes how user state is handled:

- `true` — `/home` is a persistent subvolume. Everything below it survives, so
  `persistUser` contributions are **not** applied (there is nothing to
  re-create).
- `false` — `/home` lives in the rolled root and is wiped on boot. User
  contributions to `persistUser` are mounted back from
  `<persistenceDir>/home/<user>` by the impermanence module.

Pick `false` if you want every user to opt in to each path they keep;
`true` is the lower-effort option and a sensible default for machines that are
not being actively experimented on.

## Persisting paths (`persistHost` / `persistUser`)

Persistence is collected through the `persistHost` and `persistUser` quirks.
Any aspect (including a host/user aspect) can contribute lists; the collectors
concatenate contributions and de-duplicate the result:

- `persistHost` is consumed by
  `core.impermanence.persist-host-collector` and written to
  `environment.persistence.<persistenceDir>`.
- `persistUser` is consumed by
  `core.impermanence.persist-user-collector`. It becomes
  `home.persistence.<persistenceDir>` for Home Manager users, or
  `environment.persistence.<persistenceDir>.users.<name>` for users without
  Home Manager.

### Host paths

Host entries accept absolute paths, either as strings or as attribute sets
when ownership/mode matters:

```nix
den.aspects.my-host.persistence = {
  persistHost = {
    directories = [
      "/etc/nixos"
      {
        directory = "/var/lib/my-service";
        user = "my-service";
        group = "my-service";
        mode = "0700";
      }
    ];

    files = [
      "/etc/ssh/ssh_host_ed25519_key"
    ];
  };
};
```

### User paths

User entries are **relative to the user's home directory**. The collector
writes them into the Home Manager or NixOS persistence option automatically, so
do not prefix them with `$HOME` or `/home/<user>`:

```nix
den.aspects.my-user.persistence = {
  persistUser = {
    directories = [
      ".local/share/Anki2"
      ".config/syncthing"
    ];

    files = [
      ".config/git/config"
    ];
  };
};
```

Most user aspects already declare what they need (for example Anki, mpv, awww,
Syncthing, and sops). Only add paths for state produced by software that does
not have an aspect yet.

## Enabling impermanence on a host

A minimal host layout:

```nix
# modules/hosts/<host>/aspect/hardware.nix
includes = [
  den.aspects.core.disks.disko
  den.aspects.core.disks.esp
  den.aspects.core.disks.root-btrfs
  den.aspects.core.disks.swap
  den.aspects.core.impermanence.btrfs
];
```

```nix
# modules/hosts/<host>/entry/<host>.nix
den.hosts.x86_64-linux.<host> = {
  settings = {
    core.disks.disko-collector.devicePath = "/dev/disk/by-id/<disk>";
    core.disks.swap.size = "16G";

    core.impermanence = {
      persistenceDir = "/persist";
      mountHomeDir = false;
      btrfs.disk-partition = "/dev/disk/by-partlabel/disk-<host>-root";
    };
  };
};
```

The disk aspects create `<persistenceDir>` (and `/home` when `mountHomeDir` is
true) as btrfs subvolumes through the `diskoConfig` quirk. If you change
`persistenceDir` later, move the existing data by hand before rebooting.

## Rolling root (`core.impermanence.btrfs`)

Including `den.aspects.core.impermanence` alone fails the build, as nothing
would reset the root. Include the btrfs subaspect instead, which includes it
and archives the old root and creates a fresh one at every boot:

```nix
includes = [
  den.aspects.core.disks.root-btrfs
  den.aspects.core.impermanence.btrfs
];

settings.core.impermanence.btrfs.disk-partition =
  "/dev/disk/by-id/<disk>-part2";
```

`disk-partition` points at the btrfs filesystem holding the root and persist
subvolumes (not a subvolume path). The initrd service:

1. mounts the filesystem on `/btrfs_tmp`;
2. renames the current root subvolume to
   `<persistenceDir>/old_roots/<Mon-DD-YYYY_HH:MM>`;
3. creates a new empty root subvolume and syncs the filesystem.

If the EFI `HibernateLocation` variable exists (the machine resumed from
hibernation), the roll is skipped for that boot. The script is defensive: a
missing block device, a failed mount, or a filesystem that does not contain the
expected `/nix` and persist subvolumes produces a warning and boots the existing
root instead of deleting somebody else's data.

With `mountHomeDir = false`, `/home` is part of the root, so each archive in
`old_roots` also holds whatever users didn't persist. Keep the retention bounds
in mind. With `true`, `/home` is its own subvolume and isn't archived.

## Pruning archived roots

Archives are pruned by `den.aspects.core.impermanence.btrfs.prune-old-roots`:

```nix
includes = [
  den.aspects.core.impermanence.btrfs
  den.aspects.core.impermanence.btrfs.prune-old-roots
];
```

The newest `minKeep` archives always survive. Of the rest, those beyond `maxKeep` or
older than `deleteOlderThanDays` are deleted; `null` turns either rule off. The timer is
persistent, so a machine that was off during a scheduled run prunes at the next
opportunity. Pruning runs inside the persist subvolume, so it does not need to mount the
raw device.

`prune-old-roots` only prunes what the rolling-root service created; it does
**not** enable rolling by itself.

## Migrating existing state (`just migrate`)

When enabling impermanence on an already-running host, `just migrate`
(`.#persist-migrate`) copies every path declared in `environment.persistence` and
`home.persistence` into `<persistenceDir>` before rebooting into a rolled root:

```bash
# Preview what would be created/copied on the current host
sudo just migrate --dry-run

# Copy declared paths into persistent storage (stopping services if needed)
sudo just migrate --stop-service syncthing --stop-service grafana

# Also give partitions the labels the new configuration finds them by
sudo just migrate --relabel

# Or target a remote host over SSH
just migrate <host> --target-host root@<ip>
```

Before changing anything, it checks that the new configuration finds its disks on
this machine, and stops if not. A partition it finds by a label the partition
doesn't have yet, such as disko's `disk-<diskName>-root`, can be named with
`--relabel`, which only changes the name in the partition table. That is refused
when the running system boots by the partition's current name, since its older
generations would then stop booting: rename it as in
[Renaming labels without reinstalling](disks.md#renaming-labels-without-reinstalling)
instead. Encrypted partitions, and ones with another file system than the
configuration says, are only reported.

Then it creates the btrfs subvolumes the host mounts, if any are missing, and
copies into them what the running system has there. The root subvolume is the
exception: it is created empty, as impermanence wants it. With `mountHomeDir = true`,
that is all of `/home`. The old files are kept, either in the old root or as
`<name>.persist-migrate-old`, but what changes in them after the copy isn't carried
over, so reboot soon.

The subvolume of `<persistenceDir>` is also mounted until you reboot, so that the
copies end up in it. Pass `--no-bootstrap` to skip all of this.

`/nix` isn't copied, since installing the system recreates it. If the host had no
`/nix` subvolume yet, the script creates an empty one and tells you. Fill it before
you reboot into the new configuration, which wouldn't boot otherwise:

1. Boot a live USB and mount the host's file systems below `/mnt`, with the `subvol=`
   options from its configuration.
2. Run `nixos-install` as in [new-machine.md](new-machine.md#7-install).

If `/nix` is a plain directory in the top level of the disk, the script leaves it
alone. Rename it from the live USB and create the subvolume in its place first. Move
`persist` into it as well if `<persistenceDir>` is below `/nix`.

Pass `--user <name>` (comma-separated) to restrict Home Manager persistence to
specific users. Nothing is deleted by the script; verify the copied state and
then reboot.

## Interaction with sops

`security.sops` cooperates with impermanence so key files survive
reboots. In both cases you specify the path **without** the persistence
prefix — the aspect adds it when the host uses an ephemeral root:

| Entity | Setting | Path style |
|---|---|---|
| Host | `security.sops.ageKeyFile` | Absolute, e.g. `/var/lib/sops-nix/key.txt`. |
| Host | `security.sops.sshKeyPaths` | Absolute, e.g. `/etc/ssh/ssh_host_ed25519_key`. |
| User | `security.sops.ageKeyFile` | Relative to the home directory, e.g. `.config/sops/age/keys.txt`. |

The host files are added to `persistHost`; the user key file is added to
`persistUser`. With `mountHomeDir = false` the user key lands under
`<persistenceDir>/home/<user>/...`; with `mountHomeDir = true` `/home` is
already persistent, so no prefix is needed.

See [sops-secrets.md](sops-secrets.md) for creating the keys and secrets.

## Caveats

- **btrfs only.** A non-btrfs root fails the aspect's assertion instead of
  producing a half-working layout.
- **`persistenceDir` is a mountpoint and a subvolume.** Do not place it below
  another rolled path or point it at a directory that already contains data.
- **Changing `persistenceDir` or `mountHomeDir` changes what is mounted where.**
  Migrate data manually before rebuilding.
- **Rolling root is opt-in.** Persistence works without
  `core.impermanence.btrfs`; pruning without it does nothing.
- **Hibernation skips the roll for that boot**, but the archived root is still
  subject to pruning later.

[impermanence]: https://github.com/nix-community/impermanence
