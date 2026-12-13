# Monitoring (Prometheus + Grafana)

The monitoring stack is three aspects, plus an optional exposure:

| Aspect | Where it goes | Purpose |
|---|---|---|
| `den.aspects.sys.prometheus.node-exporter` | every monitored host | Exposes node metrics. |
| `den.aspects.sys.prometheus` | the collector host | Scrapes `node_exporter` targets and retains the TSDB. |
| `den.aspects.sys.grafana` | the collector host | Grafana with a provisioned Prometheus datasource and Node Exporter Full dashboard. |
| `den.aspects.sys.tailscale-exposure.grafana` | the collector host | Optional: serves Grafana over the tailnet (includes `sys.grafana`). |

<!-- toc -->

- [Collecting metrics](#collecting-metrics)
- [Prometheus](#prometheus)
- [Grafana](#grafana)
- [Creating the secrets](#creating-the-secrets)
- [Reaching Grafana](#reaching-grafana)
- [Example](#example)
- [Verification](#verification)

<!-- tocstop -->

## Collecting metrics

Currently available is node-exporter which scans the system thoroughly with general stats like RAM, CPU usage, memory but goes far beyond that.
Include `sys.prometheus.node-exporter` on every host whose metrics you want:

```nix
includes = [
  den.aspects.sys.prometheus.node-exporter
];
```

The exporter's port (`9100`) is opened in the firewall only when a collector has to
come in from outside: not for the host scraping itself, nor when both hosts include
`security.tailscale`. Collectors reach the others by host name, so those names must
resolve on your network (MagicDNS does that on a tailnet).

## Prometheus

Retention period can be configured.

```nix
settings.sys.prometheus = {
  retentionTime = "30d"; # default "14d"
};
```

Include prometheus for the host(s), which will collect data from all the hosts with `node-exporter` aspect included.

```nix
includes = [
  den.aspects.sys.prometheus
];
```

- enables Prometheus on `127.0.0.1:9090` by default;
- scrapes every target in a single `node` job every `15s`;
- persists its TSDB directory under `sys.prometheus`'s state directory
  automatically.

Prometheus itself has no authentication, which is why it stays on loopback. Setting
`listenAddress` to another address also opens its port, so do that only on a trusted
network.

## Grafana

Prometheus aspect by itself won't provide a clean interface for previewing data, which is where grafana comes in.

`sys.grafana` includes `sys.prometheus` and needs two secrets:

| Key in `grafana.yaml` | Used for |
|---|---|
| `password` | `security.admin_password` (`admin` user). |
| `key` | `security.secret_key`, which encrypts the credentials stored in Grafana's database. |

Grafana listens on `127.0.0.1:3000` by default, and its data directory is persisted
automatically. The aspect provisions:

- a Prometheus datasource at `http://127.0.0.1:9090` by default;
- the Node Exporter Full dashboard from the `node-exporter-full` flake input.

## Creating the secrets

With `security.sops` on the host, run from the repository root:

```bash
just secret assets/hosts/<host>/secrets/grafana.yaml
```

Put the following keys in it:

```yaml
password: <admin-password>
key: <random-key>
```

Generate the key with e.g. `nix shell nixpkgs#openssl -c openssl rand -hex 32`.
Keep it stable: with another `key`, Grafana can't decrypt the credentials it
already stored.

Without sops, put two files readable by the `grafana` user on the host and name
them in `settings.sys.grafana.adminPasswordFile` and `secretKeyFile`.

## Reaching Grafana

By default it is only reachable on the collector itself. Pick one:

- **Directly on the LAN:** `settings.sys.grafana.listenAddress = "0.0.0.0";`, then
  `http://<host>:3000`. The port is opened in the firewall, and it is plain HTTP.
- **Over the tailnet:** include `den.aspects.sys.tailscale-exposure.grafana`, which
  serves it at `https://<host>.<tailnet>`, and set
  `settings.security.tailscale.tailnet`. See
  [tailscale-exposure.md](../../../../docs/tailscale-exposure.md).

## Example

A host acts as the collector:

```nix
includes = [
  den.aspects.sys.prometheus.node-exporter
  den.aspects.sys.grafana
];
```

Every other host only needs:

```nix
includes = [
  den.aspects.sys.prometheus.node-exporter
];
```

## Verification

```bash
# node_exporter on a monitored host
curl -fsS http://127.0.0.1:9100/metrics | head

# Prometheus target health (collector host)
curl -fsS http://127.0.0.1:9090/api/v1/targets | jq '.data.activeTargets[].health'

# Grafana (collector host)
curl -fsS http://127.0.0.1:3000/api/health
```

The Prometheus UI shows whether each scrape target is `UP`; to open it from another
machine, run `ssh -L 9090:127.0.0.1:9090 <collector>` and visit
`http://127.0.0.1:9090/targets`. In Grafana, the provisioned `Prometheus` datasource and the
`Node Exporter Full` dashboard should appear without manual import.
