# Pi-hole (DNS, DHCP, and Tailscale)

Three aspects provide the DNS filtering stack on a server host:

| Aspect | Purpose |
|---|---|
| `den.aspects.security.pi-hole` | Pi-hole FTL + web UI, upstreams, blocklists, persistence. |
| `den.aspects.security.pi-hole-dhcp` | Turns on Pi-hole's DHCP server (includes the base aspect). |
| `den.aspects.sys.tailscale-exposure.pi-hole` | Serves the web UI over the tailnet (includes the base aspect). |

The reference deployment is the Raspberry Pi host, but the aspects are not
hardware-specific.

<!-- toc -->

- [Enabling](#enabling)
- [Pi-hole settings](#pi-hole-settings)
- [DHCP](#dhcp)
- [Tailscale exposure](#tailscale-exposure)
- [Example host](#example-host)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

<!-- tocstop -->

## Enabling

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.security.pi-hole-dhcp
  den.aspects.sys.tailscale-exposure.pi-hole
];
```

Including `pi-hole-dhcp` is enough for DNS + DHCP; including the Tailscale
exposure is enough for DNS + web UI. Both include `security.pi-hole`
automatically, so do not list it twice.

The base aspect persists both Pi-hole directories (`configDirectory` and
`stateDirectory`) automatically. There is nothing to add to `persistHost`.

## Pi-hole settings

All settings live at `host.settings.security.pi-hole`:

| Setting | Default | Notes |
|---|---|---|
| `listeningMode` | `"LOCAL"` | `"LOCAL"` accepts queries only from local subnets. Use `"ALL"` when clients are routed or come in over Tailscale. |
| `webPort` | `80` | Local HTTP port for the web UI. Must differ from the outward Tailscale Serve port. |
| `blocklists` | `[]` | URLs of blocklists (hosts format or one domain per line). |

The aspect configures Quad9 upstreams, disables DNSSEC, enables extra logging,
and adds every entry in `blocklists` through the Pi-hole API in an idempotent
systemd oneshot, followed by a gravity update.

`listeningMode = "ALL"` is required for tailnet clients and for any client on a
routed subnet. `LOCAL` silently drops those queries, which looks like a broken
resolver rather than a Pi-hole setting.

## DHCP

`security.pi-hole-dhcp` makes this host the LAN DHCP server and hands clients
Pi-hole as their DNS resolver. All four settings are required:

```nix
settings.security.pi-hole-dhcp = {
  address = "192.168.100.81";   # static address of this host
  router = "192.168.100.1";     # gateway advertised to clients
  dhcpStart = "192.168.100.100";
  dhcpEnd = "192.168.100.200";
};
```

The aspect enables DHCP (`rapidCommit`, multiple DNS servers), opens the DHCP
firewall port, and forces Pi-hole to answer with the configured IPv4 address
for its own hostname.

Two external steps are easy to miss:

1. **Give the host a static address.** The `address` setting is only what
   Pi-hole advertises; it does not configure the interface. Configure a static
   lease/address through your usual mechanism (for example a `dhcpcd` static
   stanza, NetworkManager, or a router reservation).
2. **Disable DHCP on the upstream router.** Two DHCP servers on one LAN race
   each other and clients will intermittently get the wrong DNS resolver.

## Tailscale exposure

`sys.tailscale-exposure.pi-hole` publishes the web UI with Tailscale Serve on
port `8443` by default, proxying to `settings.security.pi-hole.webPort`:

```nix
settings = {
  security.pi-hole.listeningMode = "ALL";

  sys.tailscale-exposure.pi-hole.domain =
    "<host>.<tailnet>.ts.net";
};
```

`domain` is used as `services.pihole-web.hostName` so dashboard redirects and
API calls agree with the served URL. The exposure also opens its outward port.

If clients should use Pi-hole for DNS over the tailnet, set the Tailscale
global nameserver in the admin console (or use split DNS) in addition to
`listeningMode = "ALL"`. DHCP cannot hand DNS settings to tailnet-only clients.

See [tailscale-exposure.md](tailscale-exposure.md) for Serve/Funnel modes and
port-collision rules.

## Example host

The Raspberry Pi host in this repository combines all three:

```nix
settings = {
  security.pi-hole = {
    listeningMode = "ALL";
    blocklists = [
      "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt"
      "https://big.oisd.nl"
    ];
  };

  security.pi-hole-dhcp = {
    address = "192.168.100.81";
    router = "192.168.100.1";
    dhcpStart = "192.168.100.100";
    dhcpEnd = "192.168.100.200";
  };

  sys.tailscale-exposure.pi-hole.domain =
    "<host>.<tailnet>.ts.net";
};
```

The host also sets a static `dhcpcd` stanza for `end0` using the same address
and gateway. Keep the two in sync.

## Verification

```bash
# DNS is answering locally
dig @127.0.0.1 example.com

# FTL is listening on port 53
ss -tlnp 'sport = :53'

# Gravity/blocklists were applied
pihole -g

# DHCP is active (from a client)
sudo journalctl -u pihole-ftl -b | grep -i dhcp
```

The web UI is reachable at `http://<host>:<webPort>` locally and at the
Tailscale Serve URL. Use `pihole status` for a quick FTL health check.

## Troubleshooting

- **Queries from Tailscale time out.** `listeningMode` is `LOCAL`; set it to
  `ALL`.
- **Web UI loads at the tailnet URL but redirects to the wrong host.**
  `sys.tailscale-exposure.pi-hole.domain` is unset or does not match the Serve
  hostname.
- **Port 8443 is already used.** Another exposure claims it. See the port
  uniqueness note in [tailscale-exposure.md](tailscale-exposure.md).
- **Blocklists are not applied after a restart.** The setup unit re-adds lists
  idempotently; check `systemctl status pihole-ftl-setup` and run
  `pihole -g` manually.
