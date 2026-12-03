# Tailscale exposures (Serve and Funnel)

The `mkTailscaleExposure` helper generates the systemd unit and host settings
for exposing a local service through [Tailscale Serve] or [Tailscale Funnel].
`mkTailscaleServe` and `mkTailscaleFunnel` are aliases that only change the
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

The helper is exposed as a module argument (`mkTailscaleExposure`,
`mkTailscaleServe`, `mkTailscaleFunnel`) by
`modules/den/lib/tailscale-exposure.nix`. It is also exported on `flake.lib`
for consumers outside this flake. It includes `den.aspects.security.tailscale`
automatically, so exposures only list their service-specific aspects in
`includes`.

## Adding an exposure

Include the exposure in the host aspect:

```nix
den.aspects.sys.tailscale-exposure.<exposure-name>
```

Then configure the services you care about in the host entry:

```nix
settings.sys.tailscale-exposure.<exposure-name> = {
  domain = "host.tail000000.ts.net";
};
```

The `port` setting of each exposure defaults to the value declared by its
aspect and can be overridden the same way:

```nix
settings.sys.tailscale-exposure.grafana.port = 8443;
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
    port = 443; # Funnel only allows 443, 8443 and 10000.
  };
  forgejo.mode = "serve";
};
```

An invalid Funnel port fails evaluation with a `Failed assertions` message.
Switching mode changes `tailscale-serve-<name>` to `tailscale-funnel-<name>`,
except where an aspect pins `serviceName` for backwards compatibility.

## Helper arguments

| Argument | Purpose |
| --- | --- |
| `name` | Service name; also the last segment of the settings path and the default unit-name suffix. |
| `description` | Aspect description, defaulting to `Expose <name> via the tailnet with Tailscale <mode>.` |
| `mode` | Default for the `mode` host setting: `"serve"` (default) or `"funnel"`. |
| `port` | Outward port and default for the generated `port` setting. |
| `portDescription` | Description for the generated `port` setting. |
| `proto` | Outward handler: `"https"` (default) or `"tcp"`. |
| `localPort` | Local port; a value or `{host, config, cfg}: ...`. Builds `http://127.0.0.1:<port>` unless overridden. |
| `localProto` | Scheme of the generated target: `"http"` (default), `"https"`, `"tcp"`, etc. |
| `localHost` | Host of the generated target, default `127.0.0.1`. |
| `target` | Full target string (or function) when the shorthand isn't enough (file paths, unix sockets, `https+insecure://`, …). |
| `endpoint` | Escape hatch returning `{proto, port, target, timeout?}` (or a function of `{host, config, cfg}`). |
| `serviceName` | Pin the systemd unit name instead of deriving it from mode and name. |
| `includes` | Extra aspects to include; `den.aspects.security.tailscale` is added automatically. |
| `hostSettings` | Additional options under `host.settings.sys.tailscale-exposure.<name>` (attrset or `{host, ...}: ...`). Merged with the auto-generated `mode`/`port`. |
| `hostConflicts` | Conflict declarations folded into the repo's conflict collectors. |
| `timeout` | `systemd.serviceConfig.TimeoutStartSec`, default `30s`. |
| `openFirewall` | Open the outward port on `tailscale0`, default `false`. |
| `extraNixos` | `{host, config, cfg, ep}: ...` fragment merged into the NixOS config. |

`extraNixos` receives the resolved host settings as `cfg`, so service-specific
wiring (Forgejo's `ROOT_URL`, Pi-hole's `hostName`, Grafana's listen address)
stays next to the exposure definition.

## Port uniqueness validation

Each exposure contributes `{port, proto, mode, service, aspectPath}` to
`den.quirks.tailscaleExposure`. The collector in
`modules/den/aspects/security/tailscale/tailscale-exposure-collector.nix`
asserts that no two exposures claim the same outward port on one host —
including a Serve and a Funnel on the same port, which Tailscale itself forbids.

`--set-path` (multiple mounts on one Funnel port) is not supported yet, so two
services cannot share a port even with different paths.

## Adding a new exposed service

1. Create `modules/den/aspects/sys/tailscale-exposure/<name>.nix`. Use
   `mkTailscaleServe` for a Serve-first service (or `mkTailscaleFunnel` for a
   Funnel-first one), set `name`, `includes`, `port` and either `localPort` or
   `target`. `description` is optional; the default mentions the name and mode.
   `mkTailscaleExposure` also defaults to Serve unless `mode` is set to
   `"funnel"`. Add `hostSettings` and `extraNixos` if the service needs them.
   As a minimal example, the Calibre-Web snippet is:

   ```nix
   {
     den,
     mkTailscaleExposure,
     ...
   }: {
     den.aspects.sys.tailscale-exposure.calibre-web = mkTailscaleExposure {
       name = "calibre-web";
       includes = [den.aspects.sys.calibre-web];
       port = 8444;
       localPort = {host, ...}: host.settings.sys.calibre-web.listenPort;
       openFirewall = true;
     };
   }
   ```

2. Include the newly created aspect for the host.
3. Set any required host settings under `settings.sys.tailscale-exposure.<name>`.

[Tailscale Funnel]: https://tailscale.com/docs/features/tailscale-funnel
[Tailscale Serve]: https://tailscale.com/docs/features/tailscale-serve
