# Pi-hole (DNS and DHCP)

Three aspects provide the DNS filtering stack on a server host:

| Aspect | Purpose |
|---|---|
| `den.aspects.security.pi-hole` | Pi-hole FTL + web UI, upstreams, blocklists, persistence. |
| `den.aspects.security.pi-hole-dhcp` | Turns on Pi-hole's DHCP server (includes the base aspect and `core.hardware.static-ipv4`). |
| `den.aspects.sys.tailscale-exposure.pi-hole` | Optional: serves the web UI over the tailnet (includes the base aspect). |

Any always-on machine on the LAN can host it.

<!-- toc -->

- [Opt-in](#opt-in)
- [Pi-hole settings](#pi-hole-settings)
- [DHCP](#dhcp)
- [Reaching the web UI](#reaching-the-web-ui)
- [Example host](#example-host)
- [Verification](#verification)
- [Troubleshooting](#troubleshooting)

<!-- tocstop -->

## Opt-in

```nix
# modules/hosts/<host>/aspect/<host>.nix
includes = [
  den.aspects.security.pi-hole-dhcp
];
```

`security.pi-hole` alone gives DNS and the web UI; `pi-hole-dhcp` adds DHCP and
includes the base aspect, so there is no need to list both.

The base aspect persists both Pi-hole directories (`configDirectory` and
`stateDirectory`) automatically. There is nothing to add to `persistHost`.

## Pi-hole settings

All settings live at `host.settings.security.pi-hole`:

| Setting | Default | Notes |
|---|---|---|
| `listeningMode` | `"LOCAL"` | `"LOCAL"` accepts queries only from local subnets. Use `"ALL"` when clients are routed or come in over a VPN such as Tailscale. |
| `webAddress` | `"127.0.0.1"` | Address the web UI listens on. Any other than loopback also opens the port in the firewall. |
| `webPort` | `80` | HTTP port for the web UI. |
| `blocklists` | `[]` | URLs of blocklists (hosts format or one domain per line). |

The aspect configures Quad9 upstreams, disables DNSSEC, enables extra logging,
and adds every entry in `blocklists` through the Pi-hole API in an idempotent
systemd oneshot, followed by a gravity update. It only adds: a list removed from
`blocklists` stays in Pi-hole until you delete it in the web UI.

`listeningMode = "ALL"` is required for any client on a routed subnet, including
tailnet clients. `LOCAL` silently drops those queries, which looks like a broken
resolver rather than a Pi-hole setting.

## DHCP

`security.pi-hole-dhcp` makes this host the LAN DHCP server and hands clients
Pi-hole as their DNS resolver. The host needs a static address for that, which
`core.hardware.static-ipv4` configures and Pi-hole reads:

```nix
settings = {
  core.hardware.static-ipv4 = {
    interface = "<interface>";    # as `ip link` names it
    address = "192.0.2.10";       # static address of this host
    router = "192.0.2.1";         # gateway, also advertised to clients
    nameservers = ["127.0.0.1"];  # the host itself uses Pi-hole
  };

  security.pi-hole-dhcp = {
    dhcpStart = "192.0.2.100";
    dhcpEnd = "192.0.2.200";
  };
};
```

The aspect enables DHCP (`rapidCommit`, multiple DNS servers), opens the DHCP
firewall port, and forces Pi-hole to answer with the configured IPv4 address
for its own hostname. `static-ipv4` works through `dhcpcd`, so it fails the build
on a host whose interfaces NetworkManager manages. With `wireless-iwd`, also set
`settings.core.hardware.wireless-iwd.networkConfiguration = false` if the static
interface is the wireless one.

**Disable DHCP on the upstream router.** Two DHCP servers on one LAN race each
other and clients will intermittently get the wrong DNS resolver. Keep the pool
clear of the host's own address and of other static ones.

## Reaching the web UI

By default it is only reachable on the host itself. Pick one:

- **Directly on the LAN:** `settings.security.pi-hole.webAddress = "0.0.0.0";`,
  then `http://<host>:<webPort>`. It is plain HTTP.
- **Over the tailnet:** include `den.aspects.sys.tailscale-exposure.pi-hole`, which
  serves it on port `8443`, and set `settings.security.tailscale.tailnet`. See
  [tailscale-exposure.md](tailscale-exposure.md).

To have tailnet clients use Pi-hole for DNS too, set `listeningMode = "ALL"` and
add the host as a global nameserver (or for split DNS) in the Tailscale admin
console. DHCP cannot hand DNS settings to tailnet-only clients.

## Example host

```nix
settings = {
  core.hardware.static-ipv4 = {
    interface = "<interface>";
    address = "192.0.2.10";
    router = "192.0.2.1";
    nameservers = ["127.0.0.1"];
  };

  security.pi-hole = {
    listeningMode = "LOCAL"; # "ALL" with routed or VPN clients
    webAddress = "0.0.0.0";
    blocklists = [
      "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/adblock/pro.plus.txt"
      "https://big.oisd.nl"
    ];
  };

  security.pi-hole-dhcp = {
    dhcpStart = "192.0.2.100";
    dhcpEnd = "192.0.2.200";
  };
};
```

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

Use `pihole status` for a quick FTL health check.

## Troubleshooting

- **Queries from Tailscale or another subnet time out.** `listeningMode` is `LOCAL`; set it to
  `ALL`.
- **Port 8443 is already used.** Another exposure claims it. See the port
  uniqueness note in [tailscale-exposure.md](tailscale-exposure.md).
- **Blocklists are not applied after a restart.** The setup unit re-adds lists
  idempotently; check `systemctl status pihole-ftl-setup` and run
  `pihole -g` manually.
