{
  amanako,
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

    hostSettings =
      amanako.lib.listenOptions {
        name = "Prometheus";
        port = 9090;
      }
      // {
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

    # Large, always changing, and only kept for a while anyway.
    backupExcludeHost = {config, ...}: {
      paths = [config.systemd.services.prometheus.serviceConfig.WorkingDirectory];
    };

    prometheusScrapers = {host, ...}: {
      onTailnet = amanako.lib.includesAspect {inherit host;} den.aspects.security.tailscale;
    };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.prometheus;
        owner = "sys.prometheus";
        name = "Prometheus";
      })
    ];

    needsCorrectClock = ["prometheus"];

    nixos = {
      host,
      prometheusMetrics,
      ...
    }: let
      cfg = host.settings.sys.prometheus;
      listener = amanako.lib.listenerOf cfg;
    in {
      networking.firewall = amanako.lib.listenFirewall listener;

      services.prometheus = {
        enable = true;
        listenAddress = listener.address;
        inherit (listener) port;
        inherit (cfg) retentionTime;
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
