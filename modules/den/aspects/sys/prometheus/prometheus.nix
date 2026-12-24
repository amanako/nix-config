{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.prometheus = {
    description = "Scrape and retain metrics.";

    includes = [
      den.policies.collect-prometheus-metrics
    ];

    hostSettings = {
      port = mkOption {
        type = lib.types.port;
        default = 9090;
        description = "Local port to listen on for this prometheus instance.";
      };

      retentionTime = mkOption {
        type = types.str;
        default = "14d";
        example = "30d";
        description = "How long to retain scraped metrics on disk.";
      };
    };

    # Prometheus keeps its TSDB under the service's working directory
    # (`/var/lib/${stateDir}`). Derive it from the effective systemd value.
    persistHost = {config, ...}: let
      stateDir = config.systemd.services.prometheus.serviceConfig.WorkingDirectory;
    in {
      directories = [
        {
          directory = stateDir;
          user = "prometheus";
          group = "prometheus";
          mode = "0700";
        }
      ];
    };

    nixos = {
      host,
      prometheusMetrics,
      ...
    }: let
      cfg = host.settings.sys.prometheus;
    in {
      services.prometheus = {
        enable = true;
        # Only Grafana on this host reads it.
        listenAddress = "127.0.0.1";
        inherit (cfg) port retentionTime;
        globalConfig.scrape_interval = "15s";
        scrapeConfigs =
          prometheusMetrics
          |> builtins.groupBy (metric: metric.job)
          |> lib.mapAttrsToList (job_name: endpoints: {
            inherit job_name;
            static_configs = [
              {
                targets =
                  endpoints
                  |> map (e: "${e.host}:${toString e.port}");
              }
            ];
          });
      };
    };
  };
}
