# Disks & encryption

How the disk layout is assembled declaratively with disko, and how the LUKS
aspect layers full-disk encryption on top. Most of the logic lives under
`modules/den/aspects/core/disks/`.

<!-- toc -->

- [The `diskoConfig` quirk](#the-diskoconfig-quirk)
  * [The collector fold](#the-collector-fold)
  * [Partition labels](#partition-labels)
  * [Renaming labels without reinstalling](#renaming-labels-without-reinstalling)
- [Standard layout](#standard-layout)
  * [`disko` and `esp`](#disko-and-esp)
  * [`root-btrfs` and `swap`](#root-btrfs-and-swap)
  * [`luks`](#luks)
  * [Disk images](#disk-images)
- [Why an ESP is mandatory](#why-an-esp-is-mandatory)
  * [Hosts include the boot partition themselves](#hosts-include-the-boot-partition-themselves)
- [LUKS encryption](#luks-encryption)
  * [Enabling the aspect](#enabling-the-aspect)
  * [Password mode (default)](#password-mode-default)
  * [Keyfile mode (unattended boot)](#keyfile-mode-unattended-boot)
  * [Keyfile via sops-nix](#keyfile-via-sops-nix)
  * [First-time setup caveats](#first-time-setup-caveats)

<!-- tocstop -->

## The `diskoConfig` quirk

`den.quirks.diskoConfig` is a data channel: every disk aspect contributes a
fragment under `diskoConfig`, and the collector folds all fragments into the single
`disko.devices.disk.main` config. The channel has three keys:

- `partitions.<name>` — a GPT partition spec (contributed by `esp`,
  `root-btrfs`, …)
- `subvolumes.<name>` — btrfs subvolume specs that get injected into the btrfs
  root content (`swap`, `impermanence`, plus the `/root` and `/nix` defaults the
  collector declares itself)
- `luks` — an optional single luks wrapper applied to the partition named by
  its `target`

### The collector fold

`disko-collector.nix` (a `den.aspects.core.disks.disko-collector`) assembles the
final config:

1. Folds `partitions` / `subvolumes` contributions with `amanako.lib.strictMerge`.
   Aspects may complete the same entry or replace a `lib.mkDefault` value, but if
   two disagree evaluation fails, also for `diskoScripts`, so nothing is formatted.
2. `applyDefaults` adds `compress=zstd` / `noatime` mount options to subvolumes
   that don't set their own.
3. `wrapLuks` wraps the partition named by the luks contribution's `target`
   (default `"root"`) in the luks layer, regardless of its filesystem type.
4. `injectSubvolumes` threads the collected subvolumes into **btrfs** content,
   seeing through the luks layer; non-btrfs content is left untouched.

The only host setting the collector needs is
`settings.core.disks.disko-collector.devicePath`.

### Partition labels

disko finds partitions by label (`/dev/disk/by-partlabel/disk-<diskName>-<partition>`),
also while installing. If the machine you install from has a disk with the same
labels, the script can mount, and then install onto, the wrong one. So
`settings.core.disks.disko-collector.diskName` defaults to the host's name. Hosts
installed before that set it to `"main"`. The running system mounts by label too,
so don't change it (or a partition's name) without renaming the labels on the disk.

### Renaming labels without reinstalling

After changing `diskName` or a partition's name, the new system and the labels on
the disk have to change together. Nothing is reformatted, but back up first.

1. Install the new system for the next boot only. `switch` would try to remount
   the partitions under labels that don't exist yet:

```bash
nixos-rebuild boot --flake .#{host} --target-host root@{host} --accept-flake-config
```

2. Check that it expects the new labels, and note the partition numbers. Stop if
   the first command still prints the old ones:

```bash
ssh root@{host} 'grep -o "disk-[a-zA-Z-]*" /nix/var/nix/profiles/system/etc/fstab | sort -u'
ssh root@{host} 'nix shell nixpkgs#gptfdisk -c sgdisk -p /dev/{disk}'
```

3. Rename the labels and reboot right away, since the host can't boot while the
   two don't match. A warning that the kernel still uses the old table is fine:

```bash
ssh root@{host} 'nix shell nixpkgs#gptfdisk -c sgdisk \
  -c 1:disk-{diskName}-ESP -c 2:disk-{diskName}-root /dev/{disk} && reboot'
```

Generations from before the change no longer boot. To go back, rename the labels
to the old ones (from another machine if needed) and pick an older generation.

## Standard layout

| Aspect            | Purpose                                                    |
| ----------------- | ---------------------------------------------------------- |
| `disko`           | Imports the disko NixOS module; includes the collector and `image-builder` |
| `esp`             | Boot partition (vfat, mounted `/boot`, type `EF00`)        |
| `root-btrfs`      | btrfs root partition filling the rest of the disk          |
| `root-ext4`       | ext4 root partition filling the rest of the disk; can't be used with impermanence |
| `swap`            | swap subvolume (`/swap`) with a `nodatacow` swapfile       |
| `zram`            | compressed RAM swap (`zramSwap.enable = true`)             |
| `luks`            | opt-in: encrypts the partition named by `target`           |

Hosts list the ones they need in `modules/hosts/<host>/aspect/hardware.nix`. A
typical unencrypted host includes `disko` + `esp` + `root-btrfs` + `swap`; a
Raspberry Pi includes `core.hardware.raspberry-pi.disko-btrfs` instead, which
bundles all but `swap` (see [rpi-setup.md](rpi-setup.md)).

### `disko` and `esp`

`disko` imports `inputs.disko.nixosModules.disko` and includes the collector and
the image builder. `esp` is included separately, and its size is set with
`settings.core.disks.esp.size` (default `"4G"`).

### `root-btrfs` and `swap`

`root-btrfs` contributes `partitions.root` as a `100%` btrfs partition
(`extraArgs = ["-f"]`). `swap` contributes
`subvolumes."/swap"` with a swapfile sized via `settings.core.disks.swap.size`,
which every host including it must set (e.g. `"16G"`).

### `luks`

Optional. See [LUKS encryption](#luks-encryption).

### Disk images

`just image <host>` (`.#images.<host>`) builds a raw disk image with the host's
layout. `image-builder`, included by `disko`, makes disko's builder VM work on
current nixpkgs. The image must fit the host's closure, swapfile and boot
partition: raise `settings.core.disks.disko.imageSize` (default `"44G"`) if it
doesn't. On a Raspberry Pi set
`settings.core.hardware.raspberry-pi.disko-btrfs.imageSize` instead.

## Why an ESP is mandatory

An EFI System Partition is a **UEFI requirement, not a bootloader requirement**.
The ESP holds the bootloader's EFI binary and the kernels it loads; every
supported x86_64 boot path in this repository is UEFI:

- `core.boot.limine` sets `boot.loader.limine.efiSupport = true` and
  `canTouchEfiVariables = true`
- `core.boot.limine.with-secure-boot` and the `boot.tweaks.*` aspects are UEFI-only

The only layout that avoids an ESP is BIOS/legacy boot
(GRUB or limine installed to the MBR), which this repository does not support.
The Raspberry Pi isn't UEFI, but its firmware reads a FAT partition too, so it
uses the same `esp` aspect (through `raspberry-pi.disko-btrfs`).

### Hosts include the boot partition themselves

`disko` doesn't include `esp`, and nothing checks that a host does, so list it
next to `disko`.

## LUKS encryption

`luks` encrypts everything except `/boot`: the collector wraps the partition
named by `target` (default `"root"`) in a luks layer, **independent of its
filesystem type** — btrfs, ext4, zfs, … all work, since disko's luks content
accepts any device type. For btrfs layouts the swap subvolume lives inside the
encrypted volume. Two unlock modes are supported; pick one.

### Enabling the aspect

```nix
# modules/hosts/<host>/aspect/hardware.nix
includes = [
  den.aspects.core.disks.disko
  den.aspects.core.disks.esp
  den.aspects.core.disks.root-btrfs
  den.aspects.core.disks.luks
  den.aspects.core.disks.swap
];
```

The aspect asserts (fail-fast at build) that the collector actually wrapped the
partition named `target` — so `luks` is valid alongside any root partition
aspect that contributes a partition with that name (e.g. `root-btrfs`).

Beware: `impermanence` as configured here contributes btrfs subvolumes (persist
dir, `/home`), which are silently dropped on non-btrfs layouts — impermanence
is effectively btrfs-only today.

### Password mode (default)

No settings needed. Disko prompts for a password when formatting, and the
initrd prompts at every boot:

```nix
settings.core.disks.luks.name = "cryptroot"; # default
```

### Keyfile mode (unattended boot)

```nix
settings.core.disks.luks.keyFile = "/boot/keyfile";
```

The keyfile is copied into the initrd at rebuild time
(`boot.initrd.secrets."/boot/keyfile" = "/boot/keyfile"`) and
`boot.initrd.luks.devices.cryptroot.keyFile` points at it, so no password is
prompted. `keyFileSize` (default 4096) must match the actual keyfile size.

This repo runs the systemd initrd (`boot.initrd.systemd.enable`), where
password fallback is *implied*: if the keyfile is missing or fails, stage 1
automatically prompts for the LUKS password. That is why the aspect exposes no
`fallbackToPassword` knob — nixpkgs forbids it (and its counterpart,
scripted stage 1, is deprecated).

### Keyfile via sops-nix

Instead of committing a cleartext keyfile, keep it as an age-encrypted sops
secret in the repo. It decrypts to a store path at build time and is baked into
the initrd, so any machine holding the host's age key can rebuild it. Requires
the `security.sops` aspect and the one-time setup from `docs/sops-secrets.md`.

A LUKS keyfile is binary, so encrypt it with sops' whole-file mode (not the
interactive `sops <file>` editing flow, which expects YAML):

```sh
# 1. generate the keyfile; size must match `keyFileSize` (default 4096)
dd if=/dev/urandom of=/tmp/luks.key bs=512 count=8

# 2. register it as a LUKS slot on a running host (do this AFTER first boot in
#    password mode; disko's luksFormat can't read the sops store path yet).
#    Prompts for an existing passphrase.
sudo cryptsetup luksAddKey /dev/disk/by-partlabel/disk-<diskName>-root /tmp/luks.key

# 3. encrypt it into the host's secrets dir, from the repository root
out=assets/hosts/<hostname>/secrets/luks-keyfile.yaml
nix run nixpkgs#sops -- encrypt --filename-override "$out" \
  --input-type binary --output-type yaml /tmp/luks.key > "$out"
git add "$out"
```

The recipients come from the generated `.sops.yaml`, which needs the host's
`security.sops.publicKey` (see [sops-secrets.md](sops-secrets.md)).

The encrypted file holds the whole keyfile under a single `data` value, so
declare the secret with `key = "data"`:

```nix
# host aspect, requires the `security.sops` aspect
sops.secrets.luks-keyfile = {
  key = "data";
  sopsFile = host.settings.security.sops.secretsDir + "/luks-keyfile.yaml";
};
```

```nix
settings.core.disks.luks = {
  keyFile = "/boot/keyfile";
  keyFileSecret = "luks-keyfile";
};
```

`sops.secrets.luks-keyfile.path` then holds exactly the bytes registered as the
slot in step 2; rebuild (`just rs`) to bake it into the initrd. See
`docs/sops-secrets.md` for age-key setup and the "0 successful groups"
troubleshooting.

### First-time setup caveats

- **Disko formats `/boot` itself.** In keyfile mode disko also uses
  `settings.keyFile` during `luksFormat`, so the keyfile must already exist at
  that path when disko runs. The reliable first-time flow is: format with
  password mode, boot, generate the keyfile on the ESP, add it as a luks key
  slot (`cryptsetup luksAddKey <device> /boot/keyfile`), then switch the host
  to keyfile mode.
