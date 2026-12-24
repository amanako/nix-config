{den, ...}: {
  # Every host's scraper record, with the host it came from. collectAll
  # crosses system boundaries, so an aarch64 scraper reaches x86_64 exporters.
  den.policies.collect-prometheus-scrapers = {host, ...}: let
    inherit (den.lib.policy) pipe;
  in [
    (
      pipe.from "prometheusScrapers"
      [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ]
    )
  ];
}
