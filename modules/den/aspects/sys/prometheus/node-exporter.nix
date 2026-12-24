{
  amanako,
  den,
  ...
}: {
  den.aspects.sys.prometheus.node-exporter = {
    description = ''
      Expose system metrics (CPU, memory, disk, network, temperature) via Prometheus node_exporter.
      This aspect alone doesn't enable prometheus, only the exporter.
      Host including `den.aspects.sys.prometheus` is the one scraping configs of all exporters.
    '';

    includes = [
      den.policies.collect-prometheus-scrapers
    ];

    hostSettings = {lib, ...}: {
      port = lib.mkOption {
        type = lib.types.port;
        default = 9100;
        description = "Port used for posting all the metrics data.";
      };
    };

    prometheusMetrics = {host, ...}: {
      job = "node";
      host = host.name;
      port = host.settings.sys.prometheus.node-exporter.port;
    };

    # It listens on every address whether or not the port is opened.
    ports = {host, ...}: [
      {
        inherit (host.settings.sys.prometheus.node-exporter) port;
        scope = "any";
        owner = "sys.prometheus.node-exporter";
        description = "node_exporter metrics";
      }
    ];

    nixos = {
      host,
      lib,
      prometheusScrapers,
      ...
    }: let
      inherit (host.settings.sys.prometheus.node-exporter) port;

      # A host scraping itself connects through loopback.
      scrapers =
        prometheusScrapers
        |> lib.filter (scraper: scraper.source.host.name != host.name);

      # Tailscale accepts everything on tailscale0 before the firewall, so the
      # port is opened only for a scraper that can't come over the tailnet:
      # either it or this host isn't on it. That assumes a single tailnet for
      # the whole fleet, and that scrapers resolve host names through MagicDNS
      # (Tailscale's default), which gives tailnet addresses. Scrapers outside
      # this flake aren't seen.
      onTailnet = amanako.lib.includesAspect {inherit host;} den.aspects.security.tailscale;
      openFirewall = lib.any (scraper: !(onTailnet && scraper.value.onTailnet)) scrapers;
    in {
      services.prometheus.exporters.node = {
        enable = true;
        enabledCollectors = [
          "hwmon"
          "systemd"
        ];
        inherit port;
      };

      # Not the exporter's own `openFirewall`: it writes a raw iptables rule,
      # which the ports collector can't see.
      networking.firewall.allowedTCPPorts = lib.mkIf openFirewall [port];
    };
  };
}
