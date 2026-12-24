{
  den.aspects.sys.prometheus.node-exporter = {
    description = ''
      Expose system metrics (CPU, memory, disk, network, temperature) via Prometheus node_exporter.
      This aspect alone doesn't enable prometheus, only the exporter.
      Host including `den.aspects.sys.prometheus` is the one scraping configs of all exporters.
    '';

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

    # Prometheus scrapes it by MagicDNS name over the tailnet, which needs no
    # firewall rule.
    ports = {host, ...}: [
      {
        inherit (host.settings.sys.prometheus.node-exporter) port;
        scope = "any";
        owner = "sys.prometheus.node-exporter";
        description = "node_exporter metrics, scraped over the tailnet";
      }
    ];

    nixos = {host, ...}: {
      services.prometheus.exporters.node = {
        enable = true;
        enabledCollectors = [
          "hwmon"
          "systemd"
        ];
        port = host.settings.sys.prometheus.node-exporter.port;
      };
    };
  };
}
