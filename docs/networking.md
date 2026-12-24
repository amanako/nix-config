# Ports and the firewall

How aspects claim ports so clashes fail the build, and when a port needs a
firewall rule.

<!-- toc -->

- [Claiming ports](#claiming-ports)
- [What is not checked](#what-is-not-checked)
- [When to open the firewall](#when-to-open-the-firewall)

<!-- tocstop -->

## Claiming ports

An aspect that makes something listen on a port claims it in the `ports` quirk
(`modules/den/quirks/ports/ports.nix`), with one record per port:

```nix
ports = {host, ...}: [
  {
    inherit (host.settings.sys.prometheus.node-exporter) port;
    scope = "any";
    owner = "sys.prometheus.node-exporter";
    description = "node_exporter metrics, scraped over the tailnet";
  }
];
```

`transport` defaults to `"tcp"`; claim UDP ports with `transport = "udp"`.
`owner` is the aspect's path under `den.aspects`, named in the error.

`scope` says which addresses the listener binds:

| Scope | Listener |
| --- | --- |
| `local` | 127.0.0.1 only, such as a service behind an exposure. |
| `tailnet` | The host's Tailscale address: Tailscale Serve and Funnel. |
| `any` | Every address (0.0.0.0), such as nginx's default `listen 443`. |

`basic.ports-collector`, included on every host, fails the build when two claims
share a port and transport and their scopes overlap: the same scope, or either
of them `any`. A `local` and a `tailnet` claim on one port coexist, since they
bind different addresses. An `any` listener is the dangerous neighbour of a
Tailscale Serve port: tailscaled answers on the tailnet address first, so the
other service starts fine but never receives tailnet traffic there.

Tailscale exposures claim their tailnet ports themselves (see
[tailscale-exposure.md](tailscale-exposure.md#port-uniqueness-validation)).

**Ports opened in the firewall are claimed for you.** Every `openFirewall`-style
option of a NixOS module, and every hand-written rule, ends up in
`config.networking.firewall`, which the collector reads. Each opened port
counts as an `any` claim by `networking.firewall`, so nothing is retyped: a
Tailscale Serve on a port the firewall opens fails the build. An explicit `any`
claim on the same port takes its place, so a service that claims its port and
opens it isn't counted twice. Port ranges are left out, and a disabled firewall
claims nothing.

## What is not checked

Ports that are neither claimed nor opened in the firewall aren't compared:
services that listen without an open port (a loopback service, or one only
reached over the tailnet) and that no aspect claims. A clash between them shows
up only at runtime, as a unit that fails to bind. NixOS has no port registry to
read them from, and a quirk contribution can't read `config` (only the
collector can). To widen the check, claim a service's ports in its aspect when
you touch it, reading them from its settings, with the scope it really binds.

To see what a host really listens on:

```bash
ss -ltnup
```

## When to open the firewall

| Where the listener is reached | Firewall rule |
| --- | --- |
| Loopback (`local`) | None: NixOS trusts `lo`. |
| The tailnet (Serve, Funnel, or any service on `tailscale0`) | None, see below. |
| A Cloudflare tunnel | None: `cloudflared` only connects outward. |
| The LAN or the internet, directly | Open it, only for what those clients need. |

**The tailnet needs no rules.** tailscaled puts its own `ts-input` chain in front
of the NixOS firewall and accepts everything arriving on `tailscale0`, so
`networking.firewall.interfaces.tailscale0` rules change nothing. Who reaches a
tailnet port is decided by the tailnet's access controls (ACLs or grants) in
the Tailscale admin console. This holds while tailscaled manages netfilter,
which is its default; check with:

```bash
iptables -S ts-input   # expect: -A ts-input -i tailscale0 -j ACCEPT
```

**The LAN is the one real decision.** A service binding every address is
reachable from every network the host is on as soon as its port is open, so:

- Prefer the service module's own option (`openFirewall`,
  `openFirewallDNS`, ...) where it has one, so the port follows the service.
- Otherwise open it per interface (`networking.firewall.interfaces.<name>`)
  rather than in `networking.firewall.allowedTCPPorts`, which opens it on all.
- Open UDP ports too where the service needs them (DNS on 53, DHCP on 67).
- A service only proxied through Tailscale or Cloudflare needs no rule: bind it
  to 127.0.0.1 and claim it as `local`.

To see what a host opens:

```bash
nix eval .#nixosConfigurations.<host>.config.networking.firewall.allowedTCPPorts
iptables -S nixos-fw   # live rules on the host
```
