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

> Server refers to hosts for which `host.settings.core.hardware.deviceType` is set to `server`.

On servers, `den.aspects.sys.tailscale-exposure.forgejo` turns on builtin ssh server listening on a port - today defaulting on 2222 - other than the default of 22 is required.
The check is only about `isServer` which in tailscale aspect sets `--ssh` as `extraSetFlags` so any other way of enabling that same port won't open the server - for example if enabling it with tailscale set --ssh by hand,
or through `extraUpFlags`, the flag reads false and the builtin server on 2222 doesn't start.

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

[forgejo]: https://forgejo.org
