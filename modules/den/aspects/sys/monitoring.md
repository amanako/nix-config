# Monitoring (Prometheus + Grafana)

The monitoring stack is three aspects plus a Tailscale exposure:

| Aspect | Where it goes | Purpose |
|---|---|---|
| `den.aspects.sys.node-exporter` | every monitored host | Exposes node metrics. |
| `den.aspects.sys.prometheus` | the collector host | Scrapes `node_exporter` targets and retains the TSDB. |
| `den.aspects.sys.grafana` | the collector host | Grafana with a provisioned Prometheus datasource and Node Exporter Full dashboard. |
| `den.aspects.sys.tailscale-exposure.grafana` | the collector host | Serves Grafana over the tailnet (includes `sys.grafana`). |

<!-- toc -->

- [Collecting metrics](#collecting-metrics)
- [Prometheus](#prometheus)
- [Grafana](#grafana)
- [Creating the secrets](#creating-the-secrets)
- [Tailscale exposure](#tailscale-exposure)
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

It enables the Prometheus `node` exporter with the `hwmon` and `systemd`
collectors, listens on host's port (default `9100` controlled by hostSettings), and opens the firewall. There is nothing necessary to
configure.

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

- enables Prometheus (on port `9090` by default) and opens the firewall;
- scrapes every target in a single `node` job every `15s`;
- persists its TSDB directory under `sys.prometheus`'s state directory
  automatically.

Prometheus itself has no authentication. Keep port `9090` on trusted networks
(or use the tailnet-only exposure pattern instead of opening it broadly).

## Grafana

Prometheus aspect by itself won't provide a clean interface for previewing data, which is where grafana comes in.

`sys.grafana` includes `sys.prometheus` and `security.sops-host`, so it expects a
sops `grafana.yaml` in the host's secret directory with two keys:

| Key | Used for |
|---|---|
| `password` | `security.admin_password` (`admin` user). |
| `key` | `security.secret_key`, the signing secret for sessions. |

`host.settings.sys.grafana.domain` sets `server.root_url` when Grafana is served
under a public/tailnet hostname:

```nix
settings.sys.grafana.domain = "<host>.<tailnet>.ts.net";
```

Grafana listens on `127.0.0.1:3000` by default and when the Tailscale exposure is used (the
exposure sets `http_addr`/`http_port`), and its data directory is persisted
automatically. The aspect provisions:

- a Prometheus datasource at `http://127.0.0.1:9090` by default;
- the Node Exporter Full dashboard from the `node-exporter-full` flake input.

## Creating the secrets

From `assets/`, create the host secret:

```bash
cd assets
nix shell nixpkgs#sops -c sops hosts/<host>/secrets/grafana.yaml
```

Put the following keys in it:

```yaml
password: <admin-password>
key: <random-session-secret>
```

Generate the session secret with e.g.
`nix shell nixpkgs#openssl -c openssl rand -hex 32`. Keep it stable: changing
`key` invalidates existing sessions. The sops file is covered by the host's
`creation_rules` entry; `git add` it afterwards.

## Tailscale exposure

To expose grafana via your tailnet, you can include tailscale-exposure direct aspect, which pulls in grafana's aspect.

```nix
includes = [
  den.aspects.sys.tailscale-exposure.grafana
];
```

The exposure forwards the tailnet port (default `443`) to Grafana's local port
(`127.0.0.1:3000`), opens the outward port, and asserts that `sys.grafana.domain`
is set so Serve and Grafana agree on the hostname. If you change the outward port,
keep it unique among Tailscale exposures (see
[tailscale-exposure.md](../../../../docs/tailscale-exposure.md)).

## Example

The Raspberry Pi host acts as the collector:

```nix
includes = [
  den.aspects.sys.node-exporter
  den.aspects.sys.prometheus
  den.aspects.sys.tailscale-exposure.grafana
];

settings = {
  sys = {
    grafana.domain = "<host>.<tailnet>.ts.net";
  };
};
```

Every other host only needs:

```nix
includes = [
  den.aspects.sys.node-exporter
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

The Prometheus UI at `http://<collector>:9090/targets` shows whether each scrape
target is `UP`. In Grafana, the provisioned `Prometheus` datasource and the
`Node Exporter Full` dashboard should appear without manual import.
