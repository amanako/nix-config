# Backups with restic

Hosts back up to each other: one runs a server, others choose it. Backups are encrypted, only store what
changed, and keep older versions. [recovery.md](../../../../../docs/recovery.md) is about getting things back.

| Aspect on the host | Does |
|---|---|
| `sys.restic.server` | Keeps the backups of the hosts choosing it. They can add, but not change or delete. |
| `sys.restic.client` | Backs the host up to a server. |
| `sys.restic.client.with-btrfs-snapshots` | The same, from a btrfs snapshot, so files don't change while they are read. |

A host can have both roles: two hosts can keep each other's backups. It can't be its own server, as a backup on the
same machine is lost together with the original.

Below, `<persistenceDir>` is the host's `settings.core.impermanence.persistenceDir`, `/nix/persist/system` by default.
A host without impermanence has none: its files are at their usual paths, such as `/var/lib/<service>`, and
[only some of them](#what-is-backed-up) are backed up, not all of `/`.

<!-- toc -->

- [How it works](#how-it-works)
  * [Two passwords](#two-passwords)
- [Setting it up](#setting-it-up)
  * [The repository password](#the-repository-password)
  * [Without sops](#without-sops)
- [What is backed up](#what-is-backed-up)
- [When it runs](#when-it-runs)
- [Looking into a backup](#looking-into-a-backup)
- [Putting files back](#putting-files-back)
- [Deleting old backups](#deleting-old-backups)

<!-- tocstop -->

## How it works

1. The client cuts its files into pieces, encrypts them, and sends the server only the pieces it doesn't have yet.
2. The server stores them in a *repository*, one directory per client. It can't read them.
3. Each backup is a *snapshot*: a list of the pieces that make up all files at that moment. So each one is complete,
   but costs only what changed. (Restic's snapshots have nothing to do with those of btrfs.)
4. To restore, the client fetches the pieces and decrypts them.

### Two passwords

| | Server password | Repository password |
|---|---|---|
| Answers | "May this host store backups here?" | "Can you read this backup?" |
| Like | the key to the storage building | the key to your own safe inside |
| Created with | `just restic-secret <host>`, in this configuration | `sudo restic-create-password` on the client, or [sops](#the-repository-password) |
| The server knows | only its hash, `serverPasswordHash` | nothing |
| If lost | create another one | **the backup is lost** |

The client "signs up" with the first: it publishes the hash, and the server it chose makes an account from it. When
the client logs in, the server hashes the password it gets and compares.

With one password for both, the server would receive the one that opens the backups.

## Setting it up

1. Include the server on one host and make it reachable: with an exposure, such as
   `den.aspects.sys.tailscale-exposure.restic-server`, or in any other way, setting
   `settings.sys.restic.server.endpoint` to its URL.
2. On the host to back up, set `settings.sys.restic.client.server` to the first host's name and include:
   - `den.aspects.sys.restic.client.with-btrfs-snapshots` if its data is on btrfs. Without impermanence, also set its
     `subvolumes`.
   - `den.aspects.sys.restic.client` otherwise. Files are then read while in use, so a database may be saved
     half-written.

   The wrong one is noticed: snapshots of another filesystem fail the build, and leaving them out on btrfs is a
   warning.
3. Create the password for the server, and put the hash it prints into `serverPasswordHash`:

   ```bash
   just restic-secret <host>
   ```

4. Create the [repository password](#the-repository-password).
5. Rebuild the server first, then the client. The first backup starts by itself within about half an hour. To see it
   work right away, start it by hand on the client. `-v` shows its progress:

   ```bash
   sudo systemctl start -v restic-backups-<server>
   ```

6. [Restore a file](#looking-into-a-backup) to see that it works.

### The repository password

It encrypts the backup. **Without it the backup is lost**, so keep a copy that is on none of the machines, such as
in a password manager.

By default it is the key `repository-password` in the host's `restic.yaml`
(`just secret assets/hosts/<host>/secrets/restic.yaml`). Everyone who can decrypt the host's secrets can then read
the backup. If one of them has their key on the server, unencrypted, whoever takes the server has both. In that case
keep the password on the host only:

```nix
settings.sys.restic.client.repositoryPasswordFile = "/var/lib/restic-client/repository-password";
```

Rebuild, then create it on the host. This prints the password once, for you to save, and never replaces an existing
one. The backup fails until then:

```bash
sudo restic-create-password
```

### Without sops

Set `repositoryPasswordFile` as above, and `serverPasswordFile` to a file with the line
`RESTIC_REST_PASSWORD=<password>`. Make the password long and random, as its hash is public, and print the hash with:

```bash
nix run nixpkgs#mkpasswd -- --method=bcrypt
```

## What is backed up

| Host | Backed up |
|---|---|
| With impermanence | All of `persistenceDir`, and `/home` with `mountHomeDir` |
| Without | What its aspects declare in `persistHost`, and its users' home directories |

`/etc/restic-client/paths` on the host lists it. For data that is in neither, such as another disk, add it on
the host's aspect:

```nix
backupPaths.paths = ["/mnt/photos"];
```

Caches and trash are always left out. Aspects leave out what they can get again, next to where they persist it.
Do the same in your own:

```nix
persistUser.directories = ["Downloads"];
backupExcludeUser.paths = ["Downloads"]; # relative to the home directory

backupExcludeHost.paths = ["/var/lib/<service>/cache"];
```

With impermanence each must be a persisted path or below one, so a typo fails the build. This isn't checked
for users with `mountHomeDir`, where the whole home directory is kept.

Snapshots leave out btrfs subvolumes nested in the ones they are taken of. `sudo btrfs subvolume list -o
<persistenceDir>` shows them: only those in `old_roots` are expected.

## When it runs

The client looks every half hour whether `interval` (20 hours) has passed since the last success, and whether
the server answers. If not, it does nothing, so the server may be a laptop. `journalctl -u restic-backup-if-due` says
which. To follow a running backup:

```bash
journalctl -fu restic-backups-<server>
```

The server looks at the dates of the backups. If a host hasn't made one for `maxAge` (3 days),
`restic-server-age.service` fails, and the server's own users get a notification. Users who don't want it can put
`den.aspects.sys.restic.server.notify` in their aspect's `excludes`.

## Looking into a backup

The client has restic with everything set, as `restic-<server>`:

```bash
sudo restic-<server> snapshots
sudo restic-<server> ls latest
sudo restic-<server> restore latest --target /tmp/restored --include <file>
sudo restic-<server> check
```

Paths start with where the file was read from: `<persistenceDir>` with impermanence, followed by `/.backup` with
snapshots. Without either they are the usual ones, such as `/var/lib/<service>`.

## Putting files back

Files are in the backup under the path they were read from, which isn't always where they belong. Which `<from>` and
`<to>` to use depends on the host:

| Host | `<from>` | `<to>` |
|---|---|---|
| Without impermanence and snapshots | `latest` | `/` |
| With impermanence, without snapshots | `latest` | `/` |
| With `with-btrfs-snapshots` | `latest:<subvolume>/.backup` | `<subvolume>` |

`<subvolume>` is the one holding the file: `<persistenceDir>` with impermanence, `/home` for home directories with
`mountHomeDir`, or one from the `subvolumes` setting. For the data of a service:

```bash
sudo systemctl stop <service>
sudo restic-<server> restore <from> --target <to> --include <path> --dry-run -vv
```

This only lists what would change. Run it again without `--dry-run -vv` to do it, then start the service.

`<path>` is where the file is below `<from>`:

| Host | `<path>` for `/var/lib/forgejo` |
|---|---|
| Without impermanence | `/var/lib/forgejo` |
| With impermanence, without snapshots | `<persistenceDir>/var/lib/forgejo` |
| With impermanence and snapshots | `/var/lib/forgejo` |

- For an older version, use an ID from `snapshots` instead of `latest`.
- Files that exist are overwritten. Newer ones that aren't in the backup stay, unless you add `--delete`. Never use
  that without `--include`: it would also delete what the backup leaves out.
- With snapshots, don't restore `latest` to `/`: the files would end up in a folder `.backup`, which also gets in the
  way of the next backup.

For a whole machine, see [recovery.md](../../../../../docs/recovery.md#restoring-a-whole-machine).

## Deleting old backups

Now and then, on the server:

```bash
sudo restic-prune <host>
```

It asks for the repository password, shows which backups would go, and deletes them once you agree. It keeps 7 daily, 5
weekly and 12 monthly ones, which `settings.sys.restic.server.keep` changes.

It isn't automatic, unlike with the `pruneOpts` of the NixOS module, because deleting takes both access and the
password. The client has the password but may not delete, so that whoever breaks into it can't destroy the backups.
The server could delete, but would then need the password next to the backup.

Look at the list before agreeing. A client that was broken into can still *add* backups, with false dates, to push out
good ones.
