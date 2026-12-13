# Tailscale

[Tailscale] provides a WireGuard-based tailnet with MagicDNS and SSO. The
`security.tailscale` aspect configures `services.tailscale`, derives routing
features from the host's role, and persists the node's state. Two subaspects
build on it:

| Aspect | Purpose |
|---|---|
| `den.aspects.security.tailscale` | Base Tailscale service, exit node, subnet routes. |
| `den.aspects.security.tailscale.authkey-sops` | Non-interactive login with a sops-encrypted auth key. |
| `den.aspects.sys.tailscale-exposure.*` | Serve/Funnel a local service (see [tailscale-exposure.md](tailscale-exposure.md)). |

<!-- toc -->

- [Enabling](#enabling)
- [Authentication](#authentication)
  * [Manual login](#manual-login)
  * [Auth key via sops](#auth-key-via-sops)
- [Roles and automatic flags](#roles-and-automatic-flags)
- [Exit node](#exit-node)
- [Subnet routes](#subnet-routes)
- [Admin approval](#admin-approval)
- [Verification](#verification)
- [Caveats](#caveats)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.security.tailscale.authkey-sops
];
```

`authkey-sops` includes the base aspect. Use `security.tailscale` alone if you
prefer to log in interactively. Including any
`sys.tailscale-exposure.*` aspect also pulls in `security.tailscale`.

The base aspect enables the service, opens the firewall, and persists
`/var/lib/tailscale`. The node keeps its identity across reboots; if the key
stored there is no longer accepted, you must log in again.

Host settings live at `host.settings.security.tailscale`:

| Setting | Default | Purpose |
|---|---|---|
| `exitNode` | `null` | Route this host's traffic through another tailnet node. |
| `advertiseRoutes` | `[]` | Subnets this **server** advertises to the tailnet. |
| `tailnet` | `null` | The tailnet's DNS name (`tail000000.ts.net`), shown in the admin console under DNS. Needed by exposures that tell their service its URL. |
| `domain` | `<hostName>.<tailnet>` | This host's MagicDNS name. Set it only when the machine has another name on the tailnet. |

## Authentication

### Manual login

Without `authkey-sops`, bring the node up by hand once after the first rebuild:

```bash
sudo tailscale up
```

The browser URL that Tailscale prints can be opened on any machine. The login
is stored in `/var/lib/tailscale` and survives reboots. If the host is
impermanent, that directory is persisted by the base aspect.

Manual login is fine for a one-off machine, but it makes rebuilds that replace
the node's state require a human. Prefer the auth key for servers.

### Auth key via sops

`authkey-sops` reads the host secret file `tailscale-authkey.yaml` and sets
`services.tailscale.authKeyFile`:

```nix
includes = [
  den.aspects.security.tailscale.authkey-sops
];

settings.security.sops = { /* host must be able to decrypt secrets */ };
```

Create the auth key in the Tailscale admin console (**Settings → Keys**) and
store it in the host's secret directory under the key `key`:

```bash
just secret assets/hosts/<host>/secrets/tailscale-authkey.yaml
```

```yaml
key: "tskey-auth-..."
```

The file lives at `security.sops.secretsDir`, so every host needs its own
encrypted copy. A key is only valid for the tailnet it was created in and
expires according to the policy you selected (or never, if you disabled
expiry). When it expires, repeat the process; the old value is replaced in
place.

If authentication fails, check `systemctl status tailscaled` and confirm the
secret decrypts (`just secret assets/hosts/<host>/secrets/tailscale-authkey.yaml`
opens it).

## Roles and automatic flags

The base aspect derives behavior from
`host.settings.core.hardware.deviceType`:

| Role | `deviceType` | Automatic flags and behavior |
|---|---|---|
| Server | `"server"` | `--ssh`, `--advertise-exit-node`, and `--advertise-routes=<list>` when routes are set. Enables the `tailscale-gro-forwarding` oneshot. |
| Client | anything else | No server flags. |

`useRoutingFeatures` follows the same roles: `"server"` enables IP forwarding,
`"client"` loosens reverse-path filtering for hosts using an exit node, and a
server that also uses one gets `"both"`. Hosts with neither role get `"none"`.

Servers run `tailscale-gro-forwarding` at boot, which turns on
`rx-udp-gro-forwarding` and turns off `rx-gro-list` on the default-route
interface. This cuts per-packet WireGuard cost for forwarded traffic (needs
Linux 6.2+ and Tailscale 1.54+). It is only installed for `deviceType =
"server"` hosts.

## Exit node

`exitNode` routes the host's internet traffic through another tailnet node:

```nix
settings.security.tailscale.exitNode = "<server>";
```

The option is an enum of the **server hosts in this flake** (minus the host
itself), not an arbitrary address. The chosen server must advertise itself as an
exit node and be approved in the admin console. The aspect adds:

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

The flag is only added for `deviceType = "server"` hosts. On a client the
setting has no effect and no warning: the value is silently ignored, because
routing features would not enable IP forwarding anyway.

Routes are advertised by the node, but they are **not usable until approved** in
the admin console (or via the API). An unapproved route shows up as a pending
route on the machine's page.

## Admin approval

Three things require action in the Tailscale admin console after the node comes
up:

1. **Exit node** — enable it under the machine's **Edit route settings**, then
   allow it in the tailnet policy (`autogroup:internet` or the relevant ACLs).
2. **Subnet routes** — approve each advertised prefix under **Edit route
   settings**.
3. **Tailscale SSH** — traffic is allowed by the tailnet policy, not by the
   host firewall. Without an SSH rule in the ACLs, `--ssh` has no effect.

For tailnet ACLs, the node attributes (`tag:server`, `tag:client`, ...) are the
usual way to grant access. This repository does not manage Tailscale ACLs.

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

## Caveats

- **`exitNode` is flake-local.** It is typed as an enum of server hostnames from
  this repository. To use a node that is not defined here, add it as a host or
  fall back to a manual `tailscale set --exit-node=...` (not persisted by the
  aspect).
- **`--ssh` opens the port; the ACL decides who can use it.** See
  [tailscale-exposure.md](tailscale-exposure.md) for exposing web services
  instead of shell access.
- **Auth keys are per host and expiring by default.** Store each host's key in
  its own sops file. Reusing one key across hosts makes rotation painful and
  loses which node authenticated with which key.
- **Routes need approval after every re-authentication** in some setups; if a
  subnet stops resolving, check the machine's route settings first.
- **The GRO oneshot is server-only.** Hosts with another `deviceType` never get
  it, even if they forward traffic through Tailscale.

[Tailscale]: https://tailscale.com
