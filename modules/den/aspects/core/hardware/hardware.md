# Hardware, GPUs, and networking

Aspects under `modules/den/aspects/core/hardware/` cover host device metadata,
GPU/NVIDIA PRIME configuration, networking, audio, Bluetooth, and board support.

| Aspect | Purpose |
|---|---|
| `den.aspects.core.hardware` | Declares `deviceType` and `gpus` host settings. |
| `den.aspects.core.hardware.nvidia` | NVIDIA driver, open kernel module toggle, and PRIME hybrid graphics. |
| `den.aspects.core.hardware.network` | Enables NetworkManager and persists `/etc/NetworkManager/system-connections`. |
| `den.aspects.core.hardware.wireless-iwd` | Enables `iwd` (as NetworkManager Wi-Fi backend) + `dhcpcd` + `wifitui`. |
| `den.aspects.core.hardware.static-ipv4` | Static IPv4 address for one interface through `dhcpcd`. |
| `den.aspects.core.hardware.bluetooth` | Enables Bluetooth (`powerOnBoot = true`) and persists `/var/lib/bluetooth`. |
| `den.aspects.core.hardware.audio` | Enables PipeWire with ALSA (32-bit) and PulseAudio compatibility. |
| `den.aspects.core.hardware.battery` | Enables `upower` for battery status. |
| `den.aspects.core.hardware.raspberry-pi.*` | Raspberry Pi support (see [rpi-setup.md](../../../../../docs/rpi-setup.md)). |
| `den.aspects.core.hardware.usb-gadget-ether-host` | Host side of a USB-C gadget tether (see [usb-gadget-ether.md](../../../../../docs/usb-gadget-ether.md)). |

<!-- toc -->

- [Device type (`core.hardware.deviceType`)](#device-type-corehardwaredevicetype)
- [GPUs and NVIDIA PRIME](#gpus-and-nvidia-prime)
  * [Finding PCI bus IDs](#finding-pci-bus-ids)
  * [NVIDIA settings](#nvidia-settings)
  * [PRIME modes and constraints](#prime-modes-and-constraints)
- [Wireless (`wireless-iwd`) and networking](#wireless-wireless-iwd-and-networking)
- [Example](#example)
- [Caveats](#caveats)

<!-- tocstop -->

## Device type (`core.hardware.deviceType`)

`host.settings.core.hardware.deviceType` is an enum (`"unspecified"`,
`"desktop"`, `"laptop"`, `"server"`). With `core.hardware.facter` it defaults to
what the report says, otherwise to `"unspecified"`. Several aspects across the repository branch on it:

- `"server"` — `security.tailscale` enables `--ssh`, `--advertise-exit-node`,
  `advertiseRoutes`, and `tailscale-gro-forwarding`;
  `sys.tailscale-exposure.forgejo` starts Forgejo's built-in SSH server;
  `basic.preferences-installer` skips installing user GUI packages.
- `"laptop"` — `core.hardware.nvidia` enables fine-grained GPU power management
  when `open = true` and `primeMode = "offload"`.

## GPUs and NVIDIA PRIME

### Finding PCI bus IDs

With `core.hardware.facter` the report fills in `gpus`, bus IDs included, so
there is nothing to look up. Without it, hybrid-graphics machines (such as
Optimus/AMD+NVIDIA laptops) must declare every GPU with its PCI bus ID under `host.settings.core.hardware.gpus`.

1. List VGA/3D controllers with domain-prefixed PCI slots:

   ```bash
   nix shell nixpkgs#pciutils -c lspci -D -d ::03xx
   ```

2. Convert each `<domain>:<bus>:<slot>.<func>` (hex) into decimal
   `PCI:<bus>@<domain>:<slot>:<func>` (or `PCI:<bus>:<slot>:<func>` when
   domain is `0`):

   ```text
   0000:01:00.0  ->  PCI:1@0:0:0   (or PCI:1:0:0)
   0000:05:00.0  ->  PCI:5@0:0:0
   ```

   Reference: [NixOS Wiki — Configuring Optimus PRIME Bus IDs][nvidia-busid].

The order in `gpus` is passed to `services.xserver.videoDrivers`; on laptops,
listing the integrated GPU alongside NVIDIA keeps the iGPU driver available. Each
`manufacturer` (`"nvidia"`, `"amd"`, `"intel"`) may appear **at most once**
(enforced by `hostConflicts`).

### NVIDIA settings

Include `den.aspects.core.hardware.nvidia` in the host aspect (it automatically
allows unfree `nvidia-x11` and `nvidia-settings`):

| Setting | Default | Purpose |
|---|---|---|
| `package` | `"stable"` | Kernel NVIDIA driver channel (`stable`, `production`, `latest`, `beta`, `new_feature`, `vulkan_beta` — filtered to channels available on the active kernel). |
| `open` | `true` | Use NVIDIA open kernel modules (required for Turing/GTX 16xx/RTX 20xx+; set `false` for Maxwell/Pascal/Volta). |
| `primeMode` | `null` | `"offload"`, `"sync"`, `"reverseSync"`, or `null`. Read-only (`null`) unless `gpus` declares at least two GPUs including `"nvidia"`. |

### PRIME modes and constraints

- **`"offload"`** (recommended for Wayland/Niri) — renders on the integrated GPU
  and exposes `nvidia-offload <cmd>` to run apps on the discrete GPU. On
  laptops with `open = true`, enables `powerManagement.enable` and
  `powerManagement.finegrained` so the dGPU powers down when idle.
- **`"sync"` / `"reverseSync"`** — X11 only (rely on `xrandr` setup commands
  that Wayland compositors do not apply) and incompatible with NVIDIA power
  management.
- If `primeMode != null`, every entry in `gpus` must have a non-empty `busId`
  (asserted by `hostConflicts`).

## Wireless (`wireless-iwd`) and networking

- `core.hardware.network` enables NetworkManager and persists
  `/etc/NetworkManager/system-connections`.
- `core.hardware.wireless-iwd` enables `iwd`, sets NetworkManager's Wi-Fi
  backend to `"iwd"`, configures `dhcpcd` on `en*`, `eth*`, `usb*`, `wlan*`, and
  installs `wifitui`.
  - Set `settings.core.hardware.wireless-iwd.networkConfiguration = false` when
    another client (such as a static `dhcpcd` stanza) manages interface IPs and
    DNS instead of `iwd`'s built-in DHCP client (`EnableNetworkConfiguration`).

## Example

```nix
# modules/hosts/<host>/aspect/hardware.nix
includes = [
  den.aspects.core.hardware.nvidia
  den.aspects.core.hardware.network
  den.aspects.core.hardware.wireless-iwd
  den.aspects.core.hardware.bluetooth
  den.aspects.core.hardware.audio
  den.aspects.core.hardware.battery
];

# modules/hosts/<host>/entry/<host>.nix
settings.core.hardware = {
  deviceType = "laptop";

  gpus = [
    {
      manufacturer = "nvidia";
      busId = "PCI:1@0:0:0";
    }
    {
      manufacturer = "amd";
      busId = "PCI:5@0:0:0";
    }
  ];

  nvidia = {
    primeMode = "offload";
    package = "latest";
  };
};
```

## Caveats

- **Desktop single-GPU NVIDIA hosts** only need to include `core.hardware.nvidia`
  (leave `gpus` empty and `primeMode` at `null`).
- **Pre-Turing GPUs** (GTX 10xx and older) fail to load with `open = true`; set
  `settings.core.hardware.nvidia.open = false`.

[nvidia-busid]: https://nixos.wiki/wiki/Nvidia#Configuring_Optimus_PRIME:_Bus_ID_Values_.28Mandatory.29
