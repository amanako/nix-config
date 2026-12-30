# Usage

General instructions for anyone willing to give config a try.
It isn't 100% foolproof at the moment so remain cautious.

<!-- toc -->

- [Cloning repo](#cloning-repo)
- [Making a config](#making-a-config)
- [Installing](#installing)
- [Using aspects](#using-aspects)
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

Set `repoRoot` on the host, or on a primary user to override the host's value, to where
this checkout will live when included aspects need to read files from it.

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
2. `aspect`: must begin with `den.aspects.${username}` for users and `den.aspects.${hostname}` for hosts:
   - Includes the aspects the user or host would like to use, and holds overrides. See
     [using-aspects.md](using-aspects.md).

Split a long `aspect` file into direct subaspects by appending a `.` and a name
(`den.aspects.${hostname}.hardware`), then include them all with `den.aspects.${hostname}._`.<br>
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

Must-have options likely have an assertion forcing repo users to make a declaration.

## Installing

[new-machine.md](new-machine.md) goes from the live ISO to a working system: hardware report, keys,
password, formatting and installing. For a Raspberry Pi, see [rpi-setup.md](rpi-setup.md).

On a machine already running NixOS with this configuration, `just rs` builds and activates it, and `just rb`
activates it at the next boot.

## Using aspects

[using-aspects.md](using-aspects.md) explains how to include aspects, set their
settings, override them and opt out.

Cross-aspect guides in `docs/`:

- [settings.md](settings.md) — how settings are generated, for aspect authors.
- [integrations.md](integrations.md) — what aspects do when another one is there too.
- [networking.md](networking.md) — claiming ports and when to open the firewall.
- [first-logins.md](first-logins.md) — passwords and other first steps in each service.
- [preferences.md](preferences.md) — `user.preferences` (`editor`, `term`, `browser`, `fileManager`, `monofont`, fallbacks).
- [channels.md](channels.md) — `defaultChannel`, `packageChannels`, and `userPackageChannels`.
- [disks.md](disks.md) and [impermanence.md](impermanence.md) — declarative disko layouts, LUKS, and rolling btrfs roots.
- [recovery.md](recovery.md) — what to back up, restoring files or a whole machine, lost keys.
- [sops-secrets.md](sops-secrets.md) — age key setup and secret decryption with `sops-nix`.
- [tailscale.md](tailscale.md) and [tailscale-exposure.md](tailscale-exposure.md) — tailnet routing and Serve/Funnel helpers.
- [rpi-setup.md](rpi-setup.md) and [usb-gadget-ether.md](usb-gadget-ether.md) — Raspberry Pi installation and USB-C tether.
- [pi-hole.md](pi-hole.md) — DNS and ad blocking for the network.
- [included.md](included.md) — what is included, and [tips.md](tips.md) — practical notes.
- [development.md](development.md) and [ci.md](ci.md) — working on the configuration, deploying, and what CI does.

## Secure boot setup

After rebuilding, extra steps are needed to enable secure boot.

For [limine]: check out [secure-boot-setup.md](../modules/den/aspects/core/boot/limine/secure-boot-setup.md)
(and [setup-for-existing-installations.md](../modules/den/aspects/core/boot/limine/setup-for-existing-installations.md)
for updating UEFI boot order on existing machines).

[import-tree]: https://github.com/denful/import-tree
[limine]: https://github.com/Limine-Bootloader/Limine
