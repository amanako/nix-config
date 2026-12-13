# OpenSSH (`security.ssh`)

`den.aspects.security.ssh` configures the OpenSSH server (`sshd`) of a host
including it, and the `ssh` client + `ssh-agent` of a user including it. Include
it on both if you need both; a host doesn't pass it on to its users.

<!-- toc -->

- [Enabling and settings](#enabling-and-settings)
- [Authorizing keys (step-by-step)](#authorizing-keys-step-by-step)
- [Persistence](#persistence)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling and settings

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.security.ssh
];
```

Host settings under `host.settings.security.ssh`:

| Setting | Default | Purpose |
|---|---|---|
| `permitRootLogin` | `"no"` | Passed to `services.openssh.settings.PermitRootLogin` (`yes`, `without-password`, `prohibit-password`, `forced-commands-only`, `no`). |
| `addresses` | `{}` | Addresses the server is reachable at, e.g. `{lan = "192.0.2.10";}`. Each becomes the alias `<host>-<name>` for users including `security.ssh.peers`. |
| `loginUser` | the primary user | User those aliases log in as. |
| `rootAuthorizedKeys` | `[]` | SSH public keys added to `users.users.root.openssh.authorizedKeys.keys`. |

Password authentication is **hardened off** (`PasswordAuthentication = false`,
`KbdInteractiveAuthentication = false`), and `hm` enables `programs.ssh`
(`enableDefaultConfig = false`) plus `services.ssh-agent`.

Users including `den.aspects.security.ssh.peers` get SSH aliases for the other
hosts in the flake: `<host>-<name>` from `addresses`, `<host>-lan` from
`core.hardware.static-ipv4` and `<host>-usb` from a USB tether.

## Authorizing keys (step-by-step)

Because password logins are disabled, configure public keys **before** relying
on SSH on a headless machine:

1. Generate an SSH keypair on your client machine if you do not have one:

   ```bash
   ssh-keygen -t ed25519
   ```

2. Copy the contents of `~/.ssh/id_ed25519.pub` into either:
   - a user's `user.openssh.authorizedKeys.keys` in their user aspect, or
   - `host.settings.security.ssh.rootAuthorizedKeys` (with
     `permitRootLogin = "prohibit-password"`) in the host entry.

   ```nix
   # modules/hosts/<host>/entry/<host>.nix
   settings.security.ssh = {
     permitRootLogin = "prohibit-password";
     rootAuthorizedKeys = [
       "ssh-ed25519 AAAA... user@host"
     ];
   };
   ```

3. Rebuild and verify login from the client (`ssh <user>@<host>`).

## Persistence

`security.ssh` automatically reads `config.services.openssh.hostKeys` and adds
every host key path to `persistHost.files`, so SSH host fingerprints survive
reboots on impermanent systems.

## Caveats

- **Do not lock yourself out.** Leaving `authorizedKeys` empty while
  `PasswordAuthentication = false` makes SSH unreachable unless Tailscale SSH
  is active on a `"server"` host.
- **Home Manager `enableDefaultConfig = false`.** Add explicit `programs.ssh.settings`
  in your user aspect if you want custom per-host SSH client options.
