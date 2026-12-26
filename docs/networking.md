# Ports and the firewall

How aspects claim ports so clashes fail the build, and when a port needs a
firewall rule.

<!-- toc -->

- [Claiming ports](#claiming-ports)
- [A service's listener](#a-services-listener)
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
    description = "node_exporter metrics";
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

## A service's listener

A service's base aspect owns where it listens (see
[design.md](design.md#a-service-owns-its-listener)), with the helpers in
`modules/den/lib/listener.nix`:

```nix
den.aspects.sys.grafana = {
  hostSettings = amanako.lib.listenOptions {
    name = "Grafana";
    port = 3000;
  };

  ports = {host, ...}: [
    (amanako.lib.listenClaim {
      listener = amanako.lib.listenerOf host.settings.sys.grafana;
      owner = "sys.grafana";
      name = "Grafana";
    })
  ];

  nixos = {host, ...}: let
    listener = amanako.lib.listenerOf host.settings.sys.grafana;
  in {
    networking.firewall = amanako.lib.listenFirewall listener;
    services.grafana.settings.server = {
      http_addr = listener.address;
      http_port = listener.port;
    };
  };
};
```

`listenAddress` defaults to `127.0.0.1`, which an exposure on the host reaches.
Set it to `0.0.0.0` (or `::`, or one address) to reach the service directly;
its port is then claimed as `any` and opened in the firewall. An exposure, or
another service on the host, connects with `amanako.lib.connectTo listener`,
which turns a wildcard address into loopback. Pass `prefix = "web"` for a
second listener of one service (`webAddress`/`webPort` on pi-hole, whose DNS
listener is opened by its module).

These services follow it: Forgejo (website and SSH), Grafana, Prometheus, Harmonia, Calibre-Web,
Syncthing's web GUI and pi-hole's web interface.

## What is not checked

Ports that are neither claimed nor opened in the firewall aren't compared:
services that listen without an open port (a loopback service, or one only
reached over the tailnet) and that no aspect claims. A clash between them shows
up only at runtime, as a unit that fails to bind. NixOS has no port registry to
read them from, and a quirk contribution can't read `config` (only the
collector can). To widen the check, give a service's aspect
`amanako.lib.listenOptions` when you touch it.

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

- For a service with `listenAddress`, set it: the port is opened with it.
- Otherwise prefer the service module's own option (`openFirewall`,
  `openFirewallDNS`, ...) where it has one, so the port follows the service.
- Otherwise open it per interface (`networking.firewall.interfaces.<name>`)
  rather than in `networking.firewall.allowedTCPPorts`, which opens it on all.
- Open UDP ports too where the service needs them (DNS on 53, DHCP on 67).
- A service only proxied through Tailscale or Cloudflare needs no rule: leave
  it on loopback.
- A service other hosts in the fleet reach can work out the rule from them.
  `sys.prometheus` publishes each scraping host in the `prometheusScrapers`
  quirk, saying whether it is on the tailnet.
  `sys.prometheus.node-exporter` collects these records from the whole fleet,
  and opens its port only for a scraper that can't reach it over the tailnet,
  because the scraper or the exporter isn't on it. This assumes the fleet
  shares one tailnet and that scrapers resolve host names through MagicDNS.
  Scrapers outside the flake aren't seen.

To see what a host opens:

```bash
nix eval .#nixosConfigurations.<host>.config.networking.firewall.allowedTCPPorts
iptables -S nixos-fw   # live rules on the host
```
