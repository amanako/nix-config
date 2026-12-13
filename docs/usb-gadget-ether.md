# USB gadget Ethernet tether

Two cooperating aspects turn a USB data cable into a private Ethernet link:

- `den.aspects.core.hardware.usb-gadget-ether-host` — the gateway side (usually
  a laptop or desktop).
- `den.aspects.core.hardware.raspberry-pi.usb-gadget-ether-device` — the client side (meant for
  Raspberry Pi, using `g_ether`).

The host shares its internet connection over the link with NetworkManager's
`shared` method (DHCP + NAT), and the device gets a static address plus a
low-priority default route. This can be useful for reaching a headless Pi on first
boot, before Wi-Fi is configured.

<!-- toc -->

- [The pairing contract](#the-pairing-contract)
- [Host configuration](#host-configuration)
- [Device configuration](#device-configuration)
- [How the link is built](#how-the-link-is-built)
- [Verification](#verification)
- [Caveats](#caveats)

<!-- tocstop -->

## The pairing contract

Each aspect goes on a different host. The link is configured on the **device**
only; the host reads it from there, so there is nothing to keep in sync:

| Setting | Set on | Meaning | Default |
|---|---|---|---|
| `hostMac` | device | MAC the device advertises to the host (`host_addr`), by which the host recognises the link | `02:aa:aa:aa:aa:01` |
| `deviceMac` | device | Device's own MAC (`dev_addr`) | `02:aa:aa:aa:aa:02` |
| `subnet` | device | Private IPv4 subnet; the host takes `.1`, the device `.2` | `10.0.0.0/24` |
| `interfaceName` | host | Stable interface name | `usbg0` |
| `device` | host | Which device's tether to use; needed only when several hosts offer one | the only one |

Use locally administered MAC addresses (the second-least-significant bit of the
first octet set, e.g. `02:...`) that do not collide with anything else on your
network.

## Host configuration

Include the aspect on the host, for example next to the other hardware aspects:

```nix
# modules/hosts/<host>/aspect/hardware.nix
includes = [
  den.aspects.core.hardware.usb-gadget-ether-host
];
```

The defaults work as-is. To pick a device or another interface name:

```nix
settings.core.hardware.usb-gadget-ether-host = {
  device = "<pi-host>";
  interfaceName = "usbg0";
};
```

The aspect:

- renames the interface to `interfaceName` with a `systemd.network.links` entry
  matched on `hostMac`;
- creates a NetworkManager profile in `ipv4.method = "shared"` mode, handing
  the device exactly one address (`.2`) with a DHCP lease;
- opens DHCP/DNS (`udp/67`, `udp/53`, `tcp/53`) on the tether interface;
- blacklists `cdc_subset` and loads `cdc_ether`. `g_ether` exposes an ECM
  configuration next to the RNDIS/CDC-subset one; `cdc_subset` otherwise claims
  the data interface first, `cdc_ether` fails, and usbnet invents a random MAC
  that no longer matches the `.link` rule.

## Device configuration

The device aspect is intended for the Raspberry Pi and imports
`core.hardware.raspberry-pi` aspect. Include the normal
Raspberry Pi hardware aspects as well:

```nix
# modules/hosts/<pi-host>/aspect/<pi-host>.nix
includes = [
  den.aspects.core.hardware.raspberry-pi.usb-gadget-ether-device
];
```

```nix
settings.core.hardware.raspberry-pi.usb-gadget-ether-device = {
  hostMac = "02:aa:aa:aa:aa:01";
  deviceMac = "02:aa:aa:aa:aa:02";
  subnet = "10.55.0.0/24";
};
```

The device aspect pins both gadget MACs via a `g_ether` modprobe option (they
are randomized on every boot otherwise), configures `usb0` with the `.2`
address, and installs a default route through the host with metric `2000`, so a
wired or wireless uplink wins when one exists.

## How the link is built

1. Plug the Pi into the host with a **data** USB-C cable. A power-only cable
   enumerates nothing.
2. The Pi boots with `g_ether` loaded and advertises `hostMac`.
3. The host's `cdc_ether` binds the interface; `systemd.link` renames it to
   `interfaceName`.
4. NetworkManager activates the shared profile and runs DHCP on the link.
5. The Pi uses its static `10.0.0.2` (with the default `subnet`) and routes `0.0.0.0/0` via `10.0.0.1` with a high
   metric.

## Verification

On the host:

```bash
ip -brief address show usbg0
networkctl status usbg0
ping 10.0.0.2
```

On the device:

```bash
ip -brief address show usb0
ip route get 1.1.1.1   # expect "via 10.0.0.1 ... metric 2000"
ping 10.0.0.1
```

If the host interface has a random MAC instead of `hostMac`, check that
`cdc_subset` is blacklisted and that `cdc_ether` loaded:

```bash
dmesg | grep -E 'cdc_(ether|subset)|usb0|usbg0'
```

## Caveats

- **Do not reuse a `subnet` already routed on either machine.** The host
  advertises the link locally; overlapping LAN ranges produce ambiguous routes.
- **The device route is deliberately low priority.** It is a fallback uplink,
  not a replacement for Wi-Fi or Ethernet.
- **The host interface name is derived, not hard-coded at the kernel level.**
  If another device claims `usbg0`, choose a different `interfaceName`.
