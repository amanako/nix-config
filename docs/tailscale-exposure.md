# Tailscale exposures (Serve and Funnel)

The `amanako.lib.mkTailscaleExposureAspect` helper generates the systemd unit and host settings
for exposing a local service through [Tailscale Serve] or [Tailscale Funnel].
`amanako.lib.mkTailscaleServeAspect` and `amanako.lib.mkTailscaleFunnelAspect` are aliases that only change the
default mode.

<!-- toc -->

- [Overview](#overview)
- [Adding an exposure](#adding-an-exposure)
- [Choosing serve or funnel per host](#choosing-serve-or-funnel-per-host)
- [Helper arguments](#helper-arguments)
- [Port uniqueness validation](#port-uniqueness-validation)
- [Adding a new exposed service](#adding-a-new-exposed-service)

<!-- tocstop -->

## Overview

Serve is reachable only from the tailnet and accepts any outward port. Funnel is
publicly reachable and is restricted to ports `443`, `8443` and `10000`. Both
use the same CLI shape (`tailscale <serve|funnel> --yes --bg --<proto>=<port>
<target>`), so one helper covers both.

All exposures live under the `den.aspects.sys.tailscale-exposure` namespace.
Each exposure generates settings at `host.settings.sys.tailscale-exposure.<name>.*`.

It includes `den.aspects.security.tailscale`
automatically, so exposures only list their service-specific aspects in
`includes`.

## Adding an exposure

The tailnet needs HTTPS certificates enabled, and Funnel a policy attribute: see
[Before including it](tailscale.md#before-including-it). Without them the exposure's unit keeps
failing; `journalctl -u tailscale-serve-<name>` then shows a link for enabling them.

Include the exposure in the host aspect:

```nix
den.aspects.sys.tailscale-exposure.<exposure-name>
```

Exposures that tell their service its URL (Grafana, Pi-hole, Forgejo) need the
tailnet's DNS name, which Tailscale assigns. Set it once on the host:

```nix
settings.security.tailscale.tailnet = "tail000000.ts.net";
```

Removing an exposure from the config doesn't stop Tailscale from serving it. See
[Undoing it](tailscale.md#undoing-it).

Every exposure on a host is served at the host's MagicDNS name, so there is no
domain per exposure. `security.tailscale.domain` derives it as
`<hostName>.<tailnet>`; set it instead when the machine has another name on the
tailnet.

The `outwardPort` setting of each exposure defaults to the value declared by its
aspect and can be overridden the same way:

```nix
settings.sys.tailscale-exposure.grafana.outwardPort = 8443;
```

## Choosing serve or funnel per host

Every exposure declares a `mode` host setting (`"serve"` or `"funnel"`) with
the mode passed to its helper as the default. The class lambda reads
`cfg.mode`, so the unit command, unit name (unless `serviceName` is pinned) and
validation all follow the host's value:

```nix
settings.sys.tailscale-exposure = {
  grafana = {
    mode = "funnel";
    outwardPort = 443; # Funnel only allows 443, 8443 and 10000.
  };
  forgejo.mode = "serve";
};
```

An invalid Funnel port fails evaluation with a `Failed assertions` message.
Switching mode changes `tailscale-serve-<name>` to `tailscale-funnel-<name>`,
except where an aspect pins `serviceName` for backwards compatibility. After switching
from Funnel to Serve, check with `tailscale funnel status` that it is no longer public.

## Helper arguments

| Argument | Purpose |
| --- | --- |
| `name` | Service name; also the last segment of the settings path and the default unit-name suffix. |
| `description` | Aspect description, defaulting to `Expose <name> via the tailnet with Tailscale <mode>.` |
| `mode` | Default for the `mode` host setting: `"serve"` (default) or `"funnel"`. |
| `outwardPort` | Port on the tailnet address, and default for the generated `outwardPort` setting. |
| `outwardPortDescription` | Description for the generated `outwardPort` setting. |
| `proto` | Outward handler: `"https"` (default) or `"tcp"`. |
| `listener` | The service's listener, `{host, config, cfg}: amanako.lib.listenerOf host.settings.<service>`. Builds the target from its port and the address to connect to (loopback for a wildcard). Preferred over `localPort`. |
| `localPort` | Local port, for a service without `listenOptions`; a value or `{host, config, cfg}: ...`. Builds `http://<localHost>:<port>` unless overridden. |
| `localProto` | Scheme of the generated target: `"http"` (default), `"https"`, `"tcp"`, etc. |
| `localHost` | Host of the generated target, default `127.0.0.1`. |
| `target` | Full target string (or function) when the shorthand isn't enough (file paths, unix sockets, `https+insecure://`, …). |
| `endpoint` | Escape hatch returning `{proto, port, target, timeout?}` (or a function of `{host, config, cfg}`). |
| `serviceName` | Pin the systemd unit name instead of deriving it from mode and name. |
| `includes` | Extra aspects to include; `den.aspects.security.tailscale` is added automatically. |
| `hostSettings` | Additional options under `host.settings.sys.tailscale-exposure.<name>` (attrset or `{host, ...}: ...`). Merged with the auto-generated `mode`/`outwardPort`. |
| `hostConflicts` | Conflict declarations folded into the repo's conflict collectors. |
| `timeout` | `systemd.serviceConfig.TimeoutStartSec`, default `30s`. |
| `extraNixos` | `{host, config, cfg, ep, domain, url}: ...` fragment merged into the NixOS config. |

`extraNixos` receives the resolved host settings as `cfg`, the host's MagicDNS
name as `domain` and the exposure's `https://domain[:port]/` as `url`, so
service-specific wiring (Forgejo's `ROOT_URL`, Pi-hole's `hostName`) stays next
to the exposure definition. Reading `domain` or `url` fails with a message
naming `security.tailscale.tailnet` when it isn't set.

## Port uniqueness validation

Each exposure claims its `outwardPort` as `tailnet` in the `ports` quirk, so two
exposures on one Tailscale port fail the build, including a Serve and a Funnel,
which Tailscale itself forbids. It doesn't claim its target: the service claims
its own listener (see [design.md](design.md#a-service-owns-its-listener)). See
[networking.md](networking.md) for the scopes and the rules, and for why an
exposure needs no firewall rule.

`--set-path` (multiple mounts on one Funnel port) is not supported yet, so two
services cannot share a port even with different paths.

Port 22 fails the build on hosts with Tailscale SSH (`basic.machine.type = "server"`), which answers there
itself. That isn't a `ports` claim, as OpenSSH works next to it: Tailscale answers on the tailnet
address, OpenSSH on all others.

## Adding a new exposed service

1. Create `modules/den/aspects/sys/tailscale-exposure/<name>.nix`. Use
   `amanako.lib.mkTailscaleServeAspect` for a Serve-first service (or `amanako.lib.mkTailscaleFunnelAspect` for a
   Funnel-first one), set `name`, `includes`, `outwardPort` and either `listener` or
   `target`. `description` is optional; the default mentions the name and mode.
   `amanako.lib.mkTailscaleExposureAspect` also defaults to Serve unless `mode` is set to
   `"funnel"`. Add `hostSettings` and `extraNixos` if the service needs them.
   As a minimal example, the Calibre-Web snippet is:

   ```nix
   {
     den,
     amanako,
     ...
   }: {
     den.aspects.sys.tailscale-exposure.calibre-web = amanako.lib.mkTailscaleExposureAspect {
       name = "calibre-web";
       includes = [den.aspects.sys.calibre-web];
       outwardPort = 8444;
       listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.calibre-web;
     };
   }
   ```

2. Include the newly created aspect for the host.
3. Set any required host settings under `settings.sys.tailscale-exposure.<name>`.

[Tailscale Funnel]: https://tailscale.com/docs/features/tailscale-funnel
[Tailscale Serve]: https://tailscale.com/docs/features/tailscale-serve
