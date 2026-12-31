# Setting up a new machine

From the live ISO to a working system, for x86_64 machines with UEFI. For a Raspberry Pi see
[rpi-setup.md](rpi-setup.md).

> [!WARNING]
> Step 5 erases the whole disk. Back up what is on it first.

<!-- toc -->

- [1. Boot the installer](#1-boot-the-installer)
- [2. Describe the machine](#2-describe-the-machine)
  * [Hardware report](#hardware-report)
- [3. Create the keys](#3-create-the-keys)
- [4. Set the password](#4-set-the-password)
- [5. Format the disk](#5-format-the-disk)
- [6. Copy the keys and the repository](#6-copy-the-keys-and-the-repository)
- [7. Install](#7-install)
- [8. After the first boot](#8-after-the-first-boot)
- [When it doesn't boot](#when-it-doesnt-boot)

<!-- tocstop -->

`<host>` and `<user>` stand for your names throughout. The example uses btrfs with a root that is
reset at every boot ([impermanence.md](impermanence.md)), but keeps `/home`.

## 1. Boot the installer

1. In the firmware, turn Secure Boot off and boot the [NixOS ISO](https://nixos.org/download) in
   UEFI mode. Secure Boot comes back at the end.
2. Connect to the network (`nmtui` for Wi-Fi), then become root and stay in this shell for
   all following steps:

   ```bash
   sudo -i
   export NIX_CONFIG="extra-experimental-features = nix-command flakes pipe-operators
   accept-flake-config = true"
   export EDITOR=nano
   nix shell nixpkgs#git nixpkgs#just nixpkgs#age nixpkgs#mkpasswd
   ```

3. Clone the repository, or better your fork of it:

   ```bash
   git clone https://codeberg.org/amanako/nix-config.git
   cd nix-config
   ```

In a fork, delete the hosts and users you don't need, together with their folders in `assets/`. You can't
decrypt their secrets anyway.

## 2. Describe the machine

Find the disk's stable name, without a `-part` ending:

```bash
lsblk -o NAME,SIZE,MODEL
ls -l /dev/disk/by-id
```

Then create four files. [using-aspects.md](using-aspects.md) explains how they work.

```nix
# modules/hosts/<host>/entry/<host>.nix
{
  den.hosts.x86_64-linux.<host> = {
    repoRoot = "/home/<user>/nix-config"; # where `just rs` finds the repository

    settings = {
      basic = {
        machine.type = "desktop"; # or "laptop" or "server"
        time.timeZone = "Europe/London";
      };

      core = {
        disks = {
          devicePath = "/dev/disk/by-id/<disk>"; # step 5 erases it
          swap.size = "16G"; # above the RAM size if you want to hibernate
        };
        impermanence.btrfs.disk-partition = "/dev/disk/by-id/<disk>-part2";
      };

      security.sops = {
        ageKeyFile = "/var/lib/sops-nix/key.txt";
        publicKey = "age1..."; # from step 3
      };
    };
  };
}
```

```nix
# modules/hosts/<host>/aspect/<host>.nix
{den, ...}: {
  den.aspects.<host>.includes = [
    den.aspects.core.hardware.common
    den.aspects.core.hardware.facter.modules
    den.aspects.core.disks.esp
    den.aspects.core.disks.root-btrfs
    den.aspects.core.disks.swap
    den.aspects.core.impermanence.btrfs
    den.aspects.core.boot.limine # not with-secure-boot yet
    den.aspects.core.nix.common
    den.aspects.core.nix.nh
    den.aspects.security.sops.user-passwords
  ];
}
```

```nix
# modules/users/<user>/entry/<user>.nix
{
  den.hosts.x86_64-linux.<host>.users.<user> = {
    isPrimaryUser = true; # may use sudo
    sops.agePublicKey = "age1..."; # from step 3
    settings.security.sops.ageKeyFile = ".config/sops/age/keys.txt";
  };
}
```

```nix
# modules/users/<user>/aspect/<user>.nix
{den, ...}: {
  den.aspects.<user>.includes = [
    den.aspects.security.sops
  ];
}
```

Start this small, and add the desktop and everything else once the machine boots. Encrypting the
disk is the exception, since it can't be added later without formatting: see
[disks.md](disks.md#luks-encryption). With it, `disk-partition` is `/dev/mapper/cryptroot`.

### Hardware report

`core.hardware.facter` reads a [nixos-facter][facter] report of the machine. GPUs with their PCI bus IDs then
come from the hardware instead of being copied by hand, where mistakes fail quietly. It also
recognises laptops, so they can leave out `basic.machine.type`. It can't tell a server from a
desktop, so other machines always have to set it. `core.hardware.facter.modules` also takes the kernel modules, CPU microcode and firmware from it, which
a `hardware-configuration.nix` would otherwise list. Without a module for its disk a machine
doesn't boot, so don't skip this:

```bash
just facter <host>
```

> [!WARNING]
> Committing the report publishes a detailed description of your machine. The recipe strips every
> `serial` field, and facter leaves out MAC addresses and board serials, but models, firmware versions
> and the device list remain, and newer versions may add more. **Read it before
> committing**, e.g. with
> `grep -n -i -E 'serial|uuid|mac|address' assets/hosts/<host>/facter.json`.

## 3. Create the keys

The host and the user each need an age key to decrypt their secrets:

```bash
mkdir -m700 /root/keys
age-keygen -o /root/keys/host.txt
age-keygen -o /root/keys/user.txt
```

If the user already has a key on another machine, copy that one to `/root/keys/user.txt` instead.

Public keys are about 2000 characters long, because `age` creates post-quantum keys by default. These commands put
them in place of the `age1...` placeholders:

```bash
sed -i "s/\"age1\.\.\.\"/\"$(age-keygen -y /root/keys/host.txt)\"/" modules/hosts/<host>/entry/<host>.nix
sed -i "s/\"age1\.\.\.\"/\"$(age-keygen -y /root/keys/user.txt)\"/" modules/users/<user>/entry/<user>.nix
```

Then give both access to their secrets:

```bash
export SOPS_AGE_KEY_FILE=/root/keys/user.txt
git add .
just secrets-sync
```

## 4. Set the password

A user without a password can't log in, so do this before installing. Create a hash, then the
secret holding it:

```bash
mkpasswd
just secret assets/hosts/<host>/secrets/user-passwords.yaml
```

```yaml
<user>: "<hash>"
```

If you include aspects with secrets of their own, create those too. This lists what is missing, along with
the command for each:

```bash
git add .
nix build --dry-run .#nixosConfigurations.<host>.config.system.build.toplevel
```

Don't go on until it succeeds: this finds most mistakes in the config while the disk is still
untouched. It takes about 2 GB of memory, and the ISO also keeps what it downloads in memory.

## 5. Format the disk

This erases the disk in `devicePath`, then mounts the new partitions under `/mnt`. It first lists the disk and
waits for you to type `yes`, so check it there:

```bash
just disko <host>
findmnt -R /mnt
```

## 6. Copy the keys and the repository

Everything so far is in the ISO's memory and lost at reboot. The host's key goes below
`persistenceDir`, by default `/nix/persist/system`:

```bash
install -D -m600 /root/keys/host.txt /mnt/nix/persist/system/var/lib/sops-nix/key.txt
install -D -m600 /root/keys/user.txt /mnt/home/<user>/.config/sops/age/keys.txt
cp -r . /mnt/home/<user>/nix-config
```

With `mountHomeDir = false`, `/home` is reset too. Copy both of the latter below
`/mnt<persistenceDir>/home/<user>` instead, and add `persistUser.directories = ["nix-config"];` to the
user's aspect, or the repository is gone after the first boot.

Also keep a copy of both keys somewhere outside this machine, such as a password manager. Without them the
secrets can't be decrypted any more.

## 7. Install

```bash
nixos-install --no-channel-copy --no-root-passwd --flake .#<host>
nixos-enter -c 'chown -R <user>:users /home/<user>'
reboot
```

Root gets no password, as the primary user has `sudo`. With `mountHomeDir = false`, run `chown` on
`<persistenceDir>/home/<user>` instead.

## 8. After the first boot

1. Log in and commit the new files. Before pushing, read the hardware report.

   ```bash
   cd ~/nix-config
   git config --global user.name "<name>"
   git config --global user.email "<email>"
   git commit
   ```

2. Rebuild once from the installed system, to see that it works:

   ```bash
   nix shell nixpkgs#just
   just rs
   ```

3. If you want Secure Boot, follow
   [secure-boot-setup.md](../modules/den/aspects/core/boot/limine/secure-boot-setup.md).
4. Include the rest, such as a desktop and your programs ([included.md](included.md)).
5. Go through the [first logins](first-logins.md) of the services you added, and
   [approve the machine](tailscale.md#after-the-first-login) in Tailscale.

## When it doesn't boot

- **The firmware starts something else:** move Limine to the top of the
  [boot order](../modules/den/aspects/core/boot/limine/setup-for-existing-installations.md).
- **It boots, but the password is rejected:** the host couldn't decrypt it. Its key is missing at the place from
  step 6, or doesn't belong to `publicKey`.
- **It stops while mounting the disk:** the hardware report is missing or wasn't added to git.
- **It boots, but the root isn't reset:** `disk-partition` is wrong. The script then leaves everything as it
  is; `journalctl -b -u impermanence-btrfs-rolling-root` says why.

To repair it, boot the ISO again and repeat points 1 and 2 of step 1. Copy the repository from the disk, then
mount everything, this time **without** formatting:

```bash
mkdir /tmp/home
mount -o subvol=/home /dev/disk/by-partlabel/disk-<host>-root /tmp/home
cp -r /tmp/home/<user>/nix-config /root/
umount /tmp/home

cd /root/nix-config
nix run .#nixosConfigurations.<host>.config.system.build.mount
findmnt -R /mnt
```

- With an encrypted disk, first run
  `cryptsetup open /dev/disk/by-partlabel/disk-<host>-root cryptroot`, and mount `/dev/mapper/cryptroot`.
- With `mountHomeDir = false`, use `subvol=<persistenceDir>` and copy from `/tmp/home/home/<user>/nix-config`.

Fix the configuration, copy the repository back with the last command of step 6, and repeat step 7.

[facter]: https://github.com/nix-community/nixos-facter
