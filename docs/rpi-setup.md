This guide details out installation on raspberry pi. Adjust according to preferences.

Throughout this document the Raspberry Pi host is referred to as `{pi-host}`, which
stands for its name in this repo — the `nixosConfigurations.{pi-host}` attribute and
the `diskoScripts.{pi-host}` / `vms.{pi-host}` / `images.{pi-host}`
flake outputs derived from it (`just d`, `just vm`, `just image`, `just rs`).
Substitute the actual name for your Raspberry Pi host in every command below.

<!-- toc -->

  * [Prerequisites](#prerequisites)
  * [Note on SSH](#note-on-ssh)
  * [The target SD card's device path](#the-target-sd-cards-device-path)
  * [Partition layout](#partition-layout)
- [Partition and install with disko (method 1: **Recommended**)](#partition-and-install-with-disko-method-1-recommended)
  * [1. Run the `diskoScripts.{pi-host}` package](#1-run-the-diskoscriptspi-host-package)
  * [2. Install secrets](#2-install-secrets)
  * [3. Install NixOS](#3-install-nixos)
- [Build a bootable SD card image (method 2)](#build-a-bootable-sd-card-image-method-2)
  * [1. Build the image](#1-build-the-image)
  * [2. Burn the image](#2-burn-the-image)
  * [3. Install secrets](#3-install-secrets)
  * [4. Resize the root on first boot](#4-resize-the-root-on-first-boot)
- [Deploying updates after first boot](#deploying-updates-after-first-boot)
- [Reinstalling and keeping the data](#reinstalling-and-keeping-the-data)
- [Device naming notes](#device-naming-notes)

<!-- tocstop -->

### Prerequisites

Include `den.aspects.dev.emulate-aarch64` aspect. It has all the patches
which may be needed during chroot operations (like `nixos-enter` or `nixos-install`) and aarch64 emulation in general.

### Note on SSH

Before relying on SSH (_and going ahead with this installation_), make sure the Pi config has a user with your SSH public
key in `openssh.authorizedKeys.keys` (see how the other users in this repo do
it), since `PasswordAuthentication = false` and the Pi has no interactive
login set up. Configure that in the config and rebuild before first boot, or add
the key to the freshly installed system ahead of time.

The Pi can include the **USB gadget Ethernet** aspect
(`core.hardware.raspberry-pi.usb-gadget-ether-device`) along with the host PC including
`core.hardware.usb-gadget-ether-host`, which allows plugging the Pi into the host PC over a
USB-C cable and makes it appear as a USB Ethernet adapter — useful for reaching it
headlessly on first boot before it joins the Wi-Fi network via iwd or other methods.
The link's MACs and subnet are set on the Pi's aspect only; the PC reads them
from it. Users including `security.ssh.peers` get a `<pi>-usb` SSH alias for it.

### The target SD card's device path

On the live environment (PC), find the card's device path:

```bash
lsblk -o NAME,SIZE,MODEL
```

It will typically appear as `/dev/sda` or `/dev/sdb` (a USB card reader), or
`/dev/mmcblk0` (an internal card reader). Note it; you'll use it when burning the
image.

### Partition layout

The layout is assembled from all the included aspects in `den.aspects.core.disks.disko-collector`.
Include all the desired partitioning-related aspects for the device.

## Partition and install with disko (method 1: **Recommended**)

> The complete installation should take about 10-20 minutes depending on closure size.

If you'd rather lay out a real card directly (and install onto it by hand), use
the same disko config as the image.

### 1. Run the `diskoScripts.{pi-host}` package

From this repository on your PC configure the disko device and run its corresponding package. For the device path, use the one as it appears on the current host:

```bash
# via just
just disko {pi-host}
# or via nix
nix --accept-flake-config run .#diskoScripts.{pi-host}
```

`--mode destroy,format,mount` is baked into the wrapper, so this wipes the card,
formats it, and mounts it at `/mnt`. The FAT partition is mounted at `/mnt/boot`;
the root partition is mounted through its subvolumes (`/root` at `/mnt`,
`/nix` at `/mnt/nix`, and so on).

### 2. Install secrets

If managing secrets with our `security.sops` aspect, just copy it over to correct destination
(referenced by `host.settings.security.sops.(ageKeyFile|sshKeyPaths)` settings, depending on setup method) like so:

```bash
sudo install -D -m700 <path-to-file> /mnt/<path-to-destination-host-setting>
```

> Every other configured secret is decrypted and placed in place at the very end of installation by the `sops-nix` service.
> You _might see a warning about non-existent ssh keys_. It's because `sops-nix` always tries to find an ssh configured key for sops, but fails.
> You can just ignore the warning.

### 3. Install NixOS

`nixos-install` copies the Pi system closure into `/mnt` and registers it as the
installed system. Either build it here or use a system built elsewhere.

```bash
sudo nixos-install --root /mnt --flake .#{pi-host} \
  --option accept-flake-config true \
  --option extra-experimental-features "pipe-operator pipe-operators"
```

**Flash a pre-built system** (built on another machine or present on cache, e.g. because binfmt
emulation isn't set up on current one):

1. On the build host, print the store path instead of creating a `./result`
   symlink:

```bash
export closure=$(nix --accept-flake-config build --no-link --print-out-paths .#nixosConfigurations.{pi-host}.config.system.build.toplevel)
```

2. Point `nixos-install` at it instead of `--flake`:

```bash
sudo nixos-install --root /mnt --system $closure \
  --option accept-flake-config true \
  --option extra-experimental-features "pipe-operator pipe-operators"
```

## Build a bootable SD card image (method 2)

> **Not recommended**: needs a lot of space for VM depending on presence of swap, zram and in general time-consuming compared to first method, not tested well.

The Pi disk aspect configures disko's **image builder**, so the exact disko
layout (FAT boot partition + btrfs root with subvolumes + installed bootloader)
is produced as a raw disk image you can flash directly. This works for every
disko host: `.#images.<host>` / `just image <host>` emits a bootable image of
that host's own layout (use it to re-image the Pi or any other machine),
but watch out as size grows quickly - make sure enough space is allocated
in the VM (`host.settings.core.hardware.raspberry-pi.disko-btrfs.imageSize` host option).

### 1. Build the image

```bash
just image {pi-host}
```

or, to see the derivation being built:

```bash
nix --accept-flake-config build .#images.{pi-host} --print-build-logs
```

disko creates an image of `host.settings.core.hardware.raspberry-pi.disko-btrfs.imageSize` (default `12G`,
set it in the host entry if your system stores more data), partitions and formats
it, copies the system closure in, and runs the bootloader install — all inside a
build VM (on x86_64 this builds via binfmt emulation and can be slow; prefer an ARM build host or remote builder). The result is a directory containing the raw image, e.g.
`result/nixos.raw` (file name comes from `host.settings.core.hardware.raspberry-pi.disko-btrfs.imageName`).

### 2. Burn the image

```bash
# Directly with dd (raw image, no intermediate file)
sudo dd if=result/nixos.raw of=/dev/sdX bs=4M conv=fsync status=progress
# or with a graphical flasher
nix run nixpkgs#caligula -- burn result/nixos.raw
```

### 3. Install secrets

After the image is burned onto the storage medium, do the same as in [Install secrets](#3-install-secrets).

### 4. Resize the root on first boot

The btrfs root partition fills the whole fixed-size image, so it won't use all of
a larger card. After first boot (over SSH), expand it to the card:

```bash
sudo growpart /dev/mmcblk0 2
sudo btrfs filesystem resize max /
```

## Deploying updates after first boot

Flashing is only needed to get the system onto the card. Once booted, update
the Pi like any other NixOS host: switch its running system. Update it regularly if on a graphical setup, or over SSH:

```bash
sudo nixos-rebuild switch --flake .#{pi-host} --target-host {user}@{pi-host}
```

Or via `nh`, built on this machine. The first argument is an SSH destination
(an alias, `user@host` or an address); the recipe builds the configuration named
after the Pi's hostname, and nh uses sudo there unless you log in as root:

```bash
just rs root@{pi-host}           # switch now
just rb root@{pi-host}           # activate on next boot
just rb root@{pi-host} {pi-host} # build on the Pi itself
```

`--diff always` needs dix >= 3.0.0 on the Pi: include
`core.nix.nh.deploy-target` in its aspect, and pass `diff=auto` for the first
deploy that brings it there (`just rb root@{pi-host} {builder} auto`).

For a switch, prefer a destination that reaches the Pi's `sshd`, such as its
`-lan` alias (`just rs root@{pi-host}-lan`), over Tailscale SSH (a server
runs `tailscale --ssh`, so `root@{pi-host}` goes through it). Activation may
restart services the connection depends on. `core.nix.nh.deploy-target` keeps
`tailscaled` running during a switch, but if a remote switch still ends in an
error, check whether the new system is active without a boot entry:

```bash
ssh root@{pi-host}-lan 'readlink /run/current-system; readlink -f /nix/var/nix/profiles/system'
```

If the two differ, `just rb root@{pi-host}-lan` registers the running system as
the default boot entry. nh writes the boot entry only after activation succeeds.

## Reinstalling and keeping the data

Method 1 wipes the card. To keep the persisted data, copy it off and back while
the card is in your PC. `{persist-dir}` is the host's
`settings.core.impermanence.persistenceDir`, and `{backup}` a directory on the
PC's disk. The backup holds the host's private keys, so keep it readable by root only.

1. Shut the Pi down, put its card in the PC and mount the root partition
   read-only. Use the card's own device (`/dev/sdX2`), not a
   `/dev/disk/by-partlabel` path, which may belong to the PC's disk:

```bash
sudo mkdir -p /tmp/card
sudo mount -o ro,subvolid=5 /dev/sdX2 /tmp/card
sudo install -d -m700 {backup}
sudo rsync -aHAX --numeric-ids --relative \
  /tmp/card/./home /tmp/card/.{persist-dir} {backup}/
sudo umount /tmp/card
```

2. Check the copy, then [run the `diskoScripts` package](#1-run-the-diskoscriptspi-host-package).
3. Copy the data back before installing. This includes the sops key, so skip
   [Install secrets](#2-install-secrets):

```bash
findmnt -R /mnt # must list only the card's partitions
sudo rsync -aHAX --numeric-ids --relative \
  {backup}/./home {backup}/.{persist-dir} /mnt/
```

4. [Install NixOS](#3-install-nixos).

## Device naming notes

- The RPi kernel always names its SD card `/dev/mmcblk0`, partitions
  `/dev/mmcblk0p1`, `/dev/mmcblk0p2`. This is determined by the MMC controller
  and isn't configurable.
