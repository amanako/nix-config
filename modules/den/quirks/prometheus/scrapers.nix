{lib, ...}: {
  den.quirks.prometheusScrapers = {
    description = ''
      Hosts that scrape the fleet's exporters. `sys.prometheus` publishes one
      record per host, and exporters such as `sys.prometheus.node-exporter`
      collect them from the whole fleet to decide whether their port must be
      opened in the firewall.
    '';

    type = lib.types.submodule {
      options.onTailnet = lib.mkOption {
        type = lib.types.bool;
        example = true;
        description = ''
          Whether the scraping host is on the tailnet, so it reaches exporters
          through `tailscale0`, which bypasses the firewall.
        '';
      };
    };
  };
}
