# Backups and recovery

What the configuration can't bring back, how to keep a copy of it, and what to do when something is lost.
Hosts can back up to each other automatically: see
[Backups with restic](../modules/den/aspects/sys/restic/restic.md). The keys below still need a copy elsewhere.

<!-- toc -->

- [What to back up](#what-to-back-up)
- [The keys](#the-keys)
- [Everything else](#everything-else)
- [Getting files back](#getting-files-back)
  * [A file that wasn't persisted](#a-file-that-wasnt-persisted)
  * [A file from the backup](#a-file-from-the-backup)
- [Restoring a whole machine](#restoring-a-whole-machine)
- [Lost keys and passwords](#lost-keys-and-passwords)

<!-- tocstop -->

`<persistenceDir>` is the host's `settings.core.impermanence.persistenceDir`, `/nix/persist/system` by default. Hosts
without impermanence have none: there, back up `/home` and the services' directories in `/var/lib` instead, which are
at their usual paths. For a machine that doesn't boot, see [new-machine.md](new-machine.md#when-it-doesnt-boot).

## What to back up

| What | Why |
|---|---|
| Age keys of hosts and users | Without one of them, the secrets in the repository can't be read. |
| Personal SSH and GPG keys | You lose access to other machines and your signing identity. |
| `<persistenceDir>` | Everything else that survives a reboot: documents, service data, logins. |
| `/home`, with `mountHomeDir = true` | It's a separate subvolume then, not part of `<persistenceDir>`. |
| This repository | Pushing it is enough. Commits that aren't pushed exist only on your disk. |

Programs, `/nix` and the rest of the root come from the configuration.

These are not backups:

- **`old_roots`** is on the same disk, is pruned, and holds only what was *not* persisted.
- **Syncthing** copies deletions and damaged files to the other devices too.

## The keys

They are small, rarely change, and can't be recreated, so start here. Pack them into one file protected by a
passphrase. Add your personal keys to the list:

```bash
sudo tar cz -C / <host ageKeyFile> home/<user>/<user ageKeyFile> home/<user>/.ssh \
  | nix shell nixpkgs#age -c age -p -o keys.tar.gz.age
```

Leave out the leading `/` of the host's path. Store the file somewhere outside this machine, such as a USB stick or a
password manager, and keep the passphrase somewhere else than on this machine. Check that it opens:

```bash
nix shell nixpkgs#age -c age -d keys.tar.gz.age | tar tz
```

Repeat it when you [replace a key](sops-secrets.md#replacing-an-age-key).

## Everything else

With another host to back up to, use the [aspects](../modules/den/aspects/sys/restic/restic.md). By hand, for example
to an external disk:

[restic] encrypts the backup, stores only what changed, and keeps older versions. `<repo>` is a folder on an
external disk, or `sftp:<user>@<host>:<path>` on another machine. Create it once, and keep its password outside this
machine too, since the backup can't be read without it:

```bash
sudo nix run nixpkgs#restic -- init -r <repo>
```

Then, for every backup, take a snapshot first, so that files don't change while they are copied:

```bash
sudo btrfs subvolume snapshot -r <persistenceDir> <persistenceDir>/.backup
sudo nix run nixpkgs#restic -- backup -r <repo> \
  --exclude .cache --exclude steamapps/common <persistenceDir>/.backup
sudo btrfs subvolume delete <persistenceDir>/.backup
```

- `old_roots` isn't included, because snapshots leave out nested subvolumes.
- Databases of running services are copied as if the power had gone out at that moment. They are built to
  recover from that.
- With `mountHomeDir = true`, do the same for `/home`.

Now and then, check the backup and try restoring a file from it:

```bash
sudo nix run nixpkgs#restic -- check -r <repo>
```

## Getting files back

### A file that wasn't persisted

With a [rolling root](impermanence.md#rolling-root-coreimpermanencebtrfs), it is in the archive of the boot
in which it was last there:

```bash
sudo ls <persistenceDir>/old_roots
sudo cp -a <persistenceDir>/old_roots/<archive>/home/<user>/<file> ~/
```

Do it soon, since [pruning](impermanence.md#pruning-archived-roots) deletes old archives. Then
[persist the path](impermanence.md#persisting-paths-persisthost--persistuser). A deleted file that *was* persisted
isn't in the archives, only in a backup.

### A file from the backup

On a host backing up with the aspects, `sudo restic-<server>` replaces `sudo nix run nixpkgs#restic --` and
`-r <repo>` below.

```bash
sudo nix run nixpkgs#restic -- snapshots -r <repo>
sudo nix run nixpkgs#restic -- restore latest:<persistenceDir>/.backup/<folder> -r <repo> \
  --include <file> --target /tmp/restored
```

`latest` is the newest snapshot of all. If the repository holds several machines or folders, add
`--host <host> --path <persistenceDir>/.backup` so that it picks the right one.

For the data of a service, stop the service, copy the files into place with `cp -a`, and start it again.

## Restoring a whole machine

Follow [new-machine.md](new-machine.md) with these differences:

1. Skip steps 2 to 4: the host is already in the repository. If the disk is a different one, change `devicePath` and
   `disk-partition`. If other hardware changed, make a new report with `just facter <host>`.
2. After formatting, restore the backup instead of step 6. It includes the keys:

   ```bash
   nix run nixpkgs#restic -- restore latest:<persistenceDir>/.backup -r <repo> --target /mnt<persistenceDir>
   ```

   For a backup made by the aspects, `<repo>` is `/var/lib/restic/<host>` on the server, or a copy of it.
   Restoring needs the repository password.

   With `mountHomeDir = true`, restore `latest:/home/.backup` to `/mnt/home` as well.
3. Install as in step 7, without the `chown`: the backup has the right owners.

With only the keys and no backup, unpack them to the places named in step 6. The system and
its secrets come back, the data doesn't. For a Raspberry Pi, see
[Reinstalling and keeping the data](rpi-setup.md#reinstalling-and-keeping-the-data).

## Lost keys and passwords

| Lost | What to do |
|---|---|
| Host's age key | A primary user can still decrypt its secrets. Create a new key at `ageKeyFile`, set `publicKey`, run `just secrets-sync` as that user and rebuild. |
| User's age key | The host can still decrypt the *host's* secrets (below). The user's own secrets are lost: create them again. |
| Both | Delete the encrypted files and create them again with `just secret <file>`. Evaluation lists which ones are missing. |
| Login password | From another primary user, or the [ISO](new-machine.md#when-it-doesnt-boot): put a new hash into the host's `user-passwords.yaml`, then rebuild. |
| SSH host key | Nothing breaks. Other machines warn about a changed key: `ssh-keygen -R <host>` on each. If the host uses `sshKeyPaths`, it is its age key as well. |
| Secure Boot keys | Turn Secure Boot off in the firmware, then [set it up](../modules/den/aspects/core/boot/limine/secure-boot-setup.md) again. |
| Tailscale login | Create a new auth key, see [tailscale.md](tailscale.md#authentication). |

To use the host's key after losing the user's, set the user's new public key, then run on the host:

```bash
SOPS_AGE_KEY=$(sudo grep AGE-SECRET-KEY <ageKeyFile>) just secrets-sync
```

If a key may have been *stolen* rather than lost, also
[replace the secrets](sops-secrets.md#changing-who-has-access-and-rolling-keys).

[restic]: https://restic.net
