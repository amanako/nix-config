# Usage

General instructions for anyone willing to give config a try.
It isn't 100% foolproof at the moment so remain cautious.

<!-- toc -->

- [Cloning repo](#cloning-repo)
- [Making a config](#making-a-config)
- [Hardware report (recommended)](#hardware-report-recommended)
- [Build steps](#build-steps)
- [Settings (`userSettings` / `hostSettings`)](#settings-usersettings--hostsettings)
- [Secure boot setup](#secure-boot-setup)

<!-- tocstop -->

## Cloning repo

Clone and enter the repo with either of the following commands:

```
# For enabled flakes and nix-command
nix run nixpkgs#git -- clone https://codeberg.org/amanako/nix-config.git && cd nix-config

# For other users (after running installation flakes are used by default so this is temporary workaround)
nix-shell -p git --run "git clone https://codeberg.org/amanako/nix-config.git" && cd nix-config
```

Option `repoRoot` is optional and nullable. Set it on the host, or on a primary
user to override the host value, when included aspects need to read files from
the repository.

> While it is possible to read them from environment variables that behaviour is impure therefore avoided)<br>

See [Making a config](#making-a-config).

## Making a config

> Since flake uses [import-tree] to recursively import files under modules/ as long as folders or files aren't prefixed with \_ and are tracked by git, their content will be considered by default.<br>
> That means it all boils down to individual preference. Therefore following will be my current preference which is subject to change.
> I accept corrections if I am mistaken somewhere or same can be achieved in an easier-to-understand fashion.

Users can be created by making an entry in [`users`](../modules/users) directory, whereas hosts are made by adding an entry under [`hosts`](../modules/hosts) folder.<br>
Following instruction apply equally to both of them, with difference which is explained below.

Duties are split among 2 folders: `entry` and `aspect`(optional), where:

1. `entry`: must begin with `den.hosts.${architecture}.${hostname}` for hosts and `den.hosts.${architecture}.${hostname}.users.${username}` for users:
   - Is made for den's definition and options which is tasked with actually creating host/user. Where applicable it should be prioritized over `aspect`.
   - Additionally, `userSettings` and `hostSettings` overrides for particular aspects are provided, and they can be specified here by accessing settings.
2. `aspect`: must begin with `den.aspects.${username}` for users and `den.aspects.${hostname}`:
   - Main purpose in inclusion of aspects user would like to use.
   - Is reserved for potential overrides for each of classes or quirks<br>

Also, den provides direct subaspects which can be used to modularize config by appending a `.` and specifying subaspect of an aspect.
Take a look at [`hosts`](../modules/hosts) specifying their hardware requirements separately or users to find those and other examples.<br>
Moreover, one user can be declared across multiple host and even have different den options per host.
This explains the structure of attribute set:

```
{
  den.hosts.${architecture}.${hostname}.users.${username} = {
    ...
  };
}
```

For such users I would suggest making multiple files within `entry` folder with this pattern for example: `${user}-${host}.nix`.<br>
Furthermore, all files can be broken into easy-to-follow pieces which is displayed in the examples.<br>
Some users and hosts are provided as a starting point. Please reference [`users`](../modules/users) and [`hosts`](../modules/hosts).

`user.repoRoot` inherits `host.repoRoot` by default; both are nullable and may stay unset.
Set the host value (or a primary user's value) when included aspects need to read files from the repository.
Other must-have options likely have an assertion forcing repo users to make a declaration.

When using impermanence: to persist configuration add directory containing configuration to `persistHost` / `persistUser` quirk, either with:

```
persistUser.directories = [
  # Example path - made at $HOME/nix-config
  "nix-config"
  # It can be some upper path for example:
  "Documents"
  # and then copied as a subfolder
];
```

or

```nix
persistHost.directories = [
  # Typical nixos configuration path
  "/etc/nixos"
];
```

## Hardware report (recommended)

Hosts including `core.hardware.facter` read a [nixos-facter][facter] report
from `assets/hosts/$HOSTNAME/facter.json`. Their GPUs (with PCI bus IDs) and
device type then come from the hardware itself instead of being copied by hand:
a hand-typed bus ID is easy to get wrong and fails quietly. With
`core.hardware.facter.modules`, the report also sets the kernel modules, CPU
microcode and firmware a hand-written `hardware-configuration.nix` would.
Generate it on the target machine (from the live ISO when installing) before
building:

```bash
# the live ISO's hostname is "nixos", so name the host explicitly
sudo nix run nixpkgs#just -- facter $HOSTNAME
git add assets/hosts/$HOSTNAME/facter.json  # the flake only sees tracked files
```

> [!WARNING]
> A facter report describes one physical machine in detail, and committing it
> publishes that detail with your repository. The recipe strips every `serial`
> field (disks, Bluetooth, USB devices), and facter itself leaves out MAC
> addresses and board/system serials and UUIDs, but model names, firmware
> versions and the full device list remain, and a newer facter may add fields.
> **Read the report before committing it**, e.g.
> `grep -n -i -E 'serial|uuid|mac|address' assets/hosts/$HOSTNAME/facter.json`,
> and keep it out of public repositories if that detail matters to you.

Without a report, set `core.hardware.gpus` and `core.hardware.deviceType` in
the host entry instead.

## Build steps

After completing previous section:

Make sure your disk is formatted. [Disko][disko] is the recommended approach for this purpose.
If using this method running:

```bash
# no flakes
sudo nix --accept-flake-config --extra-experimental-features "nix-command flakes" run .#diskoScripts.$HOSTNAME
# flakes enabled
sudo nix run nixpkgs#just -- disko $HOSTNAME
```

should run scripts to take care of partitioning.

If this is not the case, manual partitioning is required, I recommend taking a look at this [video].

```bash
sudo nixos-install --no-channel-copy --flake .#$HOSTNAME

# Copy configuration over to desired (or persisted) folder (likely in user's home).
cp -r $CONFIG_DIRECTORY $PATH_TO_FOLDER

# reboot into new configuration
reboot
```

After completing setup running:

```
# Configuration activates after reboot
just rb
```

will build host using [nh].

## Settings (`userSettings` / `hostSettings`)

Aspects advertise typed options via `userSettings` / `hostSettings`, which den
auto-generates into the `user.settings` / `host.settings` namespace. See
[settings.md](settings.md) for the full mechanism, including that declaration is
**decoupled from consumption** (any aspect can read any `settings.<path>`), and
how it differs from quirks.

For the Tailscale Serve/Funnel exposure helpers and their settings, see
[tailscale-exposure.md](tailscale-exposure.md). For claiming ports and when to open the
firewall, see [networking.md](networking.md).

Cross-aspect guides in `docs/`:

- [preferences.md](preferences.md) — `user.preferences` (`editor`, `term`, `browser`, `fileManager`, `monofont`, fallbacks).
- [channels.md](channels.md) — `defaultChannel`, `packageChannels`, and `userPackageChannels`.
- [disks.md](disks.md) and [impermanence.md](impermanence.md) — declarative disko layouts, LUKS, and rolling btrfs roots.
- [sops-secrets.md](sops-secrets.md) — age key setup and secret decryption with `sops-nix`.
- [tailscale.md](tailscale.md) and [tailscale-exposure.md](tailscale-exposure.md) — tailnet routing and Serve/Funnel helpers.
- [rpi-setup.md](rpi-setup.md) and [usb-gadget-ether.md](usb-gadget-ether.md) — Raspberry Pi installation and USB-C tether.

## Secure boot setup

After rebuilding, extra steps are needed to enable secure boot.

For [limine]: check out [secure-boot-setup.md](../modules/den/aspects/core/boot/limine/secure-boot-setup.md)
(and [setup-for-existing-installations.md](../modules/den/aspects/core/boot/limine/setup-for-existing-installations.md)
for updating UEFI boot order on existing machines).

[disko]: https://github.com/nix-community/disko
[facter]: https://github.com/nix-community/nixos-facter
[import-tree]: https://github.com/denful/import-tree
[limine]: https://github.com/Limine-Bootloader/Limine
[nh]: https://github.com/nix-community/nh
[video]: https://www.youtube.com/watch?v=lUB2rwDUm5A
