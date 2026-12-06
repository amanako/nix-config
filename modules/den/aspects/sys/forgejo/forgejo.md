# Forgejo self-hosting

This document outlines usage of [forgejo] instance.
To begin, include `den.aspects.sys.forgejo` and follow a method of serving the instance.
You may use tailscale - include `den.aspects.sys.forgejo-serve` which also pulls in base instance.

> Server refers to hosts for whiich `host.settings.core.hardware.deviceType` is set to `server`.

For servers including tailscale aspect, `den.aspects.sys.forgejo-serve` turns on builtin ssh server listening on a port - today defaulting on 2222 - other than the default of 22 is required.
The check is only about `isServer` which in tailscale aspect sets `--ssh` as `extraSetFlags` so any other way of enabling that same port won't open the server - for example if enabling it with tailscale set --ssh by hand,
or through `extraUpFlags`, the flag reads false and the builtin server on 2222 doesn't start.

After building and serving forgejo, first user - admin - can be created with this command:
```bash
# <user> should be filled with username chosen for the forgejo instance: `host.settings.sys.forgejo.user`
sudo -u <user> env FORGEJO_WORK_DIR=<stateDir> forgejo admin user create \
  --admin --username <name> --email <email> \
  --password '<pw>' --must-change-password=false
```

or via the web UI. Unique cookie is granted to ensure this step can be completed with or without incognito mode.
If an error appears, try with incognito just in case.

Admin users can be listed like:
```bash
sudo -u <user> env FORGEJO_WORK_DIR=<stateDir> forgejo admin user list
```

Changing password is done with:
```bash
sudo -u <user> env FORGEJO_WORK_DIR=<stateDir> forgejo admin user change-password \
  --username <name> --password '<new password>' --must-change-password=false
```

 All of the commands above work because `forgejo` binary is included by default from `den.aspects.sys.forgejo`. If you get weird "Permission denied errors" despite running
 as sudo/root, check that binary is present and if not, run in a nix shell with forgejo.

[forgejo]: https://forgejo.org
