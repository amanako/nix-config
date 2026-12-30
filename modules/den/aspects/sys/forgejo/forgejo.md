# Forgejo self-hosting

This document outlines usage of [forgejo] instance.
To begin, include `den.aspects.sys.forgejo` and follow a method of serving the instance.
Pick at most one of these; both pull in the base instance:

- `den.aspects.sys.tailscale-exposure.forgejo` serves it over the tailnet. Set
  `settings.security.tailscale.tailnet` too.
- `den.aspects.sys.cloudflared.forgejo` serves it publicly through a Cloudflare tunnel
  (see [tunnel-creation.md](../cloudflared/tunnel-creation.md)).

Without either, set `settings.sys.forgejo.listenAddress` to reach it directly; the
port is then opened in the firewall.

Git over SSH is separate, and works with any of these: see [below](#git-over-ssh).

After building and serving forgejo, first user - admin - can be created with this command:
```bash
# <persistDir> is `host.settings.sys.forgejo.persistDir`, /var/lib/forgejo by default
# <user> should be filled with username chosen for the forgejo instance: `host.settings.sys.forgejo.user`
sudo -u <user> env FORGEJO_WORK_DIR=<persistDir> forgejo admin user create \
  --admin --username <name> --email <email> \
  --password '<pw>' --must-change-password=false
```

The web UI can only do this with `settings.sys.forgejo.disableRegistration = false`: the
first account registered there becomes admin, and anyone reaching the instance can register
until you turn it off again. Unique cookie is granted to ensure this step can be completed with or without incognito mode.
If an error appears, try with incognito just in case.

Admin users can be listed like:
```bash
sudo -u <user> env FORGEJO_WORK_DIR=<persistDir> forgejo admin user list
```

Changing password is done with:
```bash
sudo -u <user> env FORGEJO_WORK_DIR=<persistDir> forgejo admin user change-password \
  --username <name> --password '<new password>' --must-change-password=false
```

 All of the commands above work because `forgejo` binary is included by default from `den.aspects.sys.forgejo`. If you get weird "Permission denied errors" despite running
 as sudo/root, check that binary is present and if not, run in a nix shell with forgejo.

## Git over SSH

SSH is off until the host includes one of these. Both pull in the base instance, but no way of serving
the website:

- `den.aspects.sys.tailscale-exposure.forgejo-ssh` offers it on the tailnet, on port 2222. Set
  `settings.security.tailscale.tailnet` too.
- `den.aspects.sys.forgejo.with-ssh` alone, to reach it directly on a LAN or a public server:

  ```nix
  settings.sys.forgejo.with-ssh = {
    listenAddress = "0.0.0.0"; # also opens the port in the firewall
    endpoint.domain = "ssh.example.com";
  };
  ```

It is Forgejo's own SSH server, on port 2222 by default because the host's SSH server or Tailscale SSH usually has 22,
for logging in to the host itself.

### Which port to set

| Setting | The port |
|---|---|
| `sys.forgejo.with-ssh.listenPort` | Forgejo opens on the host |
| `sys.forgejo.with-ssh.endpoint.port` | people connect to; the same as `listenPort` unless you set it |
| `sys.tailscale-exposure.forgejo-ssh.outwardPort` | people connect to through the Tailscale exposure |

The first two differ with **port forwarding**: a router (or a VPS) takes connections on one port and passes them to
another port on the host. For example, a router forwarding its port 22 to port 2222 of the host:

```text
git clone git@ssh.example.com:<owner>/<repo>.git
  -> router, port 22       endpoint.port = 22
  -> host, port 2222       listenPort = 2222
```

The setting only tells Forgejo which port to show; you set up the forwarding on the router. With port 22, clone
addresses need no port at all.

To have Forgejo itself listen on 22, set `listenPort = 22` on a host that doesn't include `security.ssh`. Otherwise
both want the same port, and the build fails.

Add your public key on the website under **Settings → SSH / GPG keys**. Then clone with the address the
website shows, or set an alias for users including `den.aspects.security.ssh.with-peers`:

```nix
settings.sys.forgejo.with-ssh.alias = "forgejo";
```

```bash
git clone forgejo:<owner>/<repo>.git
```

SSH offers the keys in your agent and the default ones (`~/.ssh/id_ed25519`, ...). If yours is elsewhere, name it in
your user aspect, or you get `Permission denied (publickey)`:

```nix
hm.programs.ssh.settings.<alias>.identityFile = "~/keys/my_key";
```

The website shows the SSH address to everyone, also to visitors who can't reach it. HTTPS works for them.

[forgejo]: https://forgejo.org
