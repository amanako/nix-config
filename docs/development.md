# Development

[nix-direnv] is automatically enabled for all users.
To begin with development you are advised to use `direnv allow .` in repo root.
This enables automatic loading of environment and all packages each time you `cd` into directory,
all while caching results for great responsiveness.
If that doesn't fit you(possibility of running arbitrary dangerous commands)
simply run `nix develop` to enter shell with all dependencies.

## Just commands
All supported just commands can be displayed by running `just`.
This is the recommended way of interacting with repo since it's simple and focused.
Descriptions are provided.

```
  just
just --list
Available recipes:
    [config]
    facter host=hostname                              # Write this machine's nixos-facter report for a host, stripping serial numbers for privacy (run as root)
    files                                             # Write the generated files that are committed (.sops.yaml)
    migrate host=hostname *args                       # Copy persisted state into the persistent dir for a host, defaults to current host
    # Rebuild config of a host with nh and make it the default boot entry, activated after reboot, defaults to current host (built on `builder`; `host` may be an SSH destination)
    rebuild-boot host=hostname builder=hostname diff="always" # [alias: rb]
    # Rebuild and activate config of a host with nh and make it the default boot entry, defaults to current host (built on `builder`; `host` may be an SSH destination)
    rebuild-switch host=hostname builder=hostname diff="always" # [alias: rs]
    test host=hostname builder=hostname diff="always" # Test new config, defaults to current host (built on `builder`; `host` may be an SSH destination) [alias: t]

    [flake]
    check-aspects path=""                             # Check that every aspect works as the only one its host or user includes, or only those whose path starts with `path`
    fcheck                                            # Run flake checks [alias: fc]
    fupdate *inputs                                   # Update one or more flake inputs, all when no inputs specified [alias: fu]
    fwrite                                            # Update flake inputs using "write-flake" app of flake-file [alias: fw]
    pull-flake branch="main"                          # Pull in changes from remote [alias: pf]

    [packages]
    disko host=hostname *args                         # Run disko configuration for a host, defaults to current host [alias: d]
    image host=hostname                               # Build a raw SD card image for a host, defaults to current host
    repl                                              # Enter nix repl with flake.nix from repo root [alias: r]
    vm host=hostname                                  # Spin up a virtual machine for a host, defaults to current host

    [secrets]
    anki-sync-secret user_at_host                     # Create a user's account on their Anki sync server: a generated password, encrypted for both sides
    secret path *args                                 # Create or edit an encrypted secret, e.g. assets/users/<user>/secrets/<name>.yaml
    secrets-sync                                      # Regenerate .sops.yaml and give its current recipients access to every secret (doesn't change the secrets or their data keys)
```

## Deploying to remote host

`just rs`, `just rb` and `just t` take an SSH destination as `host` and a
`builder` (both default to this machine), e.g. `just rs root@{host}-lan` builds
here and switches `{host}`. `--diff always` needs `core.nix.nh.deploy-target` on
the target; pass `diff=auto` for the deploy that first brings it there.

A switch stops changed services, then starts them again on the new system. If
the SSH connection drops between the two, the switch dies with it: the new
system is running, but the stopped services stay down and nh writes no boot
entry. Hosts with `core.hardware.deviceType = "server"` run Tailscale SSH
(`tailscale up --ssh`), whose sessions end whenever `tailscaled` restarts. So
on those hosts:

- Deploy through `sshd`, over a route that isn't Tailscale's, such as the LAN
  (`root@{host}-lan`), not through the host's tailnet name (`root@{host}`).
- Include `core.nix.nh.deploy-target`. On hosts with `security.tailscale` it
  sets `restartIfChanged = false` on `tailscaled`, so a switch never restarts
  it. A new `tailscaled` then runs only after a reboot, or after
  `systemctl restart tailscaled` from a session that isn't Tailscale SSH.

If a remote switch still fails, check the target:

```bash
ssh root@{host}-lan 'readlink /run/current-system; readlink -f /nix/var/nix/profiles/system'
ssh root@{host}-lan 'systemctl list-units --type=service --state=inactive'
```

If the two paths differ, `just rb root@{host}-lan` makes the running system
the default boot entry. Start the services that went down at the time of the
switch with `systemctl start`, or reboot.

## Pulling remote changes

In case of remote updates, run `just pull-flake` to grab latest `flake.nix` and `flake.lock` files.
Works if no changes were made to local flake files. Otherwise manual intervention with `git rebase`
is required.

For sending changes, see [CONTRIBUTING.md](../CONTRIBUTING.md). For the CI pipelines, see [ci.md](ci.md).

[nix-direnv]: https://github.com/nix-community/nix-direnv
