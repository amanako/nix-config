# Tailscale

[Tailscale] provides a WireGuard-based tailnet with MagicDNS and SSO. The
`security.tailscale` aspect configures `services.tailscale`, derives routing
features from the host's role, and persists the node's state. Two subaspects
build on it:

| Aspect | Purpose |
|---|---|
| `den.aspects.security.tailscale` | Base Tailscale service, exit node, subnet routes. |
| `den.aspects.security.tailscale.with-authkey` | Logs in by itself with an auth key. |
| `den.aspects.sys.tailscale-exposure.*` | Serve/Funnel a local service (see [tailscale-exposure.md](tailscale-exposure.md)). |

Include one of them ([how](using-aspects.md)); all others pull in `security.tailscale`.

The base aspect enables the service, opens the firewall, and persists
`/var/lib/tailscale`. The node keeps its identity across reboots; if the key
stored there is no longer accepted, you must log in again.

<!-- toc -->

- [Before including it](#before-including-it)
- [Authentication](#authentication)
  * [Manual login](#manual-login)
  * [Auth key](#auth-key)
- [After the first login](#after-the-first-login)
- [Roles and automatic flags](#roles-and-automatic-flags)
- [Exit node](#exit-node)
- [Subnet routes](#subnet-routes)
- [Verification](#verification)
- [Undoing it](#undoing-it)
- [Caveats](#caveats)

<!-- tocstop -->

## Before including it

These happen once per tailnet, in the [admin console](https://login.tailscale.com/admin):

1. **DNS → MagicDNS**: turn it on, if it isn't already. Hosts then reach each other by
   name.
2. **DNS → tailnet name**: copy it (`tail000000.ts.net`) into each host's
   `settings.security.tailscale.tailnet`. Exposures that tell their service its URL need
   it. If a machine has another name on the tailnet than its host name, set `domain` on it as
   well.
3. **DNS → HTTPS Certificates**: enable them if you want to use any
   [exposure](tailscale-exposure.md) over HTTPS. The certificates are listed in a public log,
   so the names of your machines become public with them. Rename a machine first if its name
   shouldn't be.
4. **Access controls**: only for Funnel, i.e. exposures with `mode = "funnel"`. The policy
   needs the `funnel` attribute for the hosts using it. `autogroup:member` covers machines
   you logged in as yourself, but not tagged ones, so name their tags too:

   ```json
   "nodeAttrs": [
     { "target": ["autogroup:member", "tag:server"], "attr": ["funnel"] }
   ]
   ```

## Authentication

### Manual login

Without `with-authkey`, bring the node up by hand once after the first rebuild:

```bash
sudo tailscale up
```

The browser URL that Tailscale prints can be opened on any machine. The login
is stored in `/var/lib/tailscale` and survives reboots. If the host is
impermanent, that directory is persisted by the base aspect.

Manual login is fine for a one-off machine, but it makes rebuilds that replace
the node's state require a human. Prefer the auth key for servers.

### Auth key

`with-authkey` hands Tailscale an auth key to log in with:

```nix
includes = [
  den.aspects.security.tailscale.with-authkey
];
```

On hosts including [`security.sops`](sops-secrets.md), the key comes from
`tailscale-authkey.yaml` among their secrets. Without sops, put it into a file on the host
and set `settings.security.tailscale.with-authkey.authKeyFile` to its path.

Create the auth key in the admin console (**Settings → Keys**). Leave *Ephemeral* off,
or the machine is removed from the tailnet whenever it goes offline. *Reusable* isn't needed, as
each host has its own key. With a tag, the machine belongs to the tag instead of you, and its
login doesn't expire (see [below](#after-the-first-login)). With sops, store it under the key `key`:

```bash
just secret assets/hosts/<host>/secrets/tailscale-authkey.yaml
```

```yaml
key: "tskey-auth-..."
```

The key is only used while the host is logged out. It lasts at most 90 days, but its
expiry doesn't log out a host that has already joined: create a new one only when
the host has to log in again, for example after a reinstall without its old state.

Two different keys expire here:

- The **auth key** you just created only lets the host join. It lasts at most 90 days, which
  can't be turned off, but its expiry doesn't affect a host that has already joined. Create a
  new one only when the host has to join again, for example after a reinstall without its old
  state.
- The **node key** is the host's own login, kept in `/var/lib/tailscale`. When it expires, the
  host drops off the tailnet. This is the one *Disable key expiry* in the admin console is about
  (see [below](#after-the-first-login)).

If the host doesn't join, check `systemctl status tailscaled-autoconnect` and confirm the
secret decrypts (`just secret assets/hosts/<host>/secrets/tailscale-authkey.yaml`
opens it).

## After the first login

On the **Machines** page of the admin console, open the menu of the new machine:

1. **Disable key expiry** on servers. Otherwise the login expires, by default after 180
   days, and the host drops off the tailnet until someone logs in on it again. Tagged
   machines don't expire.
2. **Edit route settings** on hosts with `basic.machine.type = "server"`: turn on *Use as exit node*, and
   approve each of the `advertiseRoutes`. Until then clients can't use them.

Tailscale SSH, which servers turn on, is governed by the `ssh` rules of the access controls, not by
the firewall or `authorized_keys`. The default policy lets you into your own machines,
asking for a browser login now and then, but not into tagged ones: add a rule for their
tag. This repository doesn't manage the policy.

## Roles and automatic flags

The base aspect derives behavior from
`host.settings.basic.machine.type`:

| Role | `basic.machine.type` | Automatic flags and behavior |
|---|---|---|
| Server | `"server"` | `--ssh`, `--advertise-exit-node`, and `--advertise-routes=<list>` when routes are set. Enables the `tailscale-gro-forwarding` oneshot. |
| Client | anything else | No server flags. |

`useRoutingFeatures` follows the same roles: `"server"` enables IP forwarding,
`"client"` loosens reverse-path filtering for hosts using an exit node, and a
server that also uses one gets `"both"`. Hosts with neither role get `"none"`.

Servers run `tailscale-gro-forwarding` at boot, which turns on
`rx-udp-gro-forwarding` and turns off `rx-gro-list` on the default-route
interface. This cuts per-packet WireGuard cost for forwarded traffic (needs
Linux 6.2+ and Tailscale 1.54+). It is only installed for `basic.machine.type =
"server"` hosts.

## Exit node

`exitNode` routes the host's internet traffic through another tailnet node:

```nix
settings.security.tailscale.exitNode = "<server>";
```

The option is an enum of the **server hosts in this flake** (minus the host
itself), not an arbitrary address. The chosen server must advertise itself as an
exit node and be [approved](#after-the-first-login). The aspect adds:

```text
--exit-node=<host>
--exit-node-allow-lan-access
```

so the host can still reach the local LAN while using the exit node. It also
changes `useRoutingFeatures` to `"client"` (or `"both"` for servers) and gives
`tailscaled-set` a retry policy, because a hostname-based `--exit-node` cannot
resolve until `tailscaled` has received its network map.

A client using an exit node would normally lose access to its own LAN, because
all traffic is routed through the exit node. The automatic
`--exit-node-allow-lan-access` flag keeps the local subnet reachable; remove it
only if you deliberately want every packet, including LAN traffic, to traverse
the exit node.

## Subnet routes

Servers can advertise LAN subnets so remote tailnet devices reach them without
an exit node:

```nix
settings.security.tailscale.advertiseRoutes = ["192.0.2.0/24"];
```

The flag is only added for `basic.machine.type = "server"` hosts. On a client the
setting has no effect and no warning: the value is silently ignored, because
routing features would not enable IP forwarding anyway.

Until [approved](#after-the-first-login), a route is only pending on the machine's page.

## Verification

```bash
tailscale status
tailscale ip -4
tailscale netcheck

# exit node in use (client)
ip route get 1.1.1.1

# advertised/approved routes (server)
tailscale status --json | jq '.Self.PrimaryRoutes, .Self.Capabilities'
```

`tailscale status` shows the peer list and marks the current exit node. On a
server, `systemctl status tailscale-gro-forwarding` confirms the GRO oneshot
ran.

## Undoing it

Tailscale keeps its preferences and Serve configuration in `/var/lib/tailscale`, and the
aspects only ever add to them. After removing something from the config, also remove it on the host:

| Removed | Run on the host |
|---|---|
| `exitNode` | `sudo tailscale set --exit-node=` |
| `advertiseRoutes` | `sudo tailscale set --advertise-routes=` |
| The `server` device type | `sudo tailscale set --ssh=false --advertise-exit-node=false` |
| An exposure | `sudo tailscale serve --https=<port> off` (`funnel` for Funnel, `--tcp=<port>` for TCP) |

`tailscale serve status` shows what is still served. A forgotten Funnel stays public.

When you remove Tailscale altogether, run `sudo tailscale logout` before the rebuild, then
delete the machine in the admin console.

## Caveats

- **`exitNode` is flake-local.** It is typed as an enum of server hostnames from
  this repository. To use a node that is not defined here, add it as a host or
  fall back to a manual `tailscale set --exit-node=...` (not persisted by the
  aspect).
- **`--ssh` opens the port; the ACL decides who can use it.** See
  [tailscale-exposure.md](tailscale-exposure.md) for exposing web services
  instead of shell access.
- **The GRO oneshot is server-only.** Hosts with another `basic.machine.type` never get
  it, even if they forward traffic through Tailscale.

[Tailscale]: https://tailscale.com
