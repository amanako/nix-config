{
  amanako,
  den,
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  flake-file.inputs.node-exporter-full = {
    url = "github:rfmoz/grafana-dashboards";
    flake = false;
  };

  den.aspects.sys.grafana = {
    description = "Grafana dashboards for Prometheus metrics, provisioned with the Node Exporter Full dashboard.";

    includes = [
      den.aspects.sys.prometheus
    ];

    # Grafana reads the files itself, so it must own them.
    hostSecrets = {
      adminPassword = {
        name = "grafanaAdminPassword";
        file = "grafana.yaml";
        key = "password";
        owner = "grafana";
        description = "Password of Grafana's admin user.";
        nixos = {path, ...}: {services.grafana.settings.security.admin_password = "$__file{${path}}";};
      };

      secretKey = {
        name = "grafanaSecretKey";
        file = "grafana.yaml";
        key = "key";
        owner = "grafana";
        description = "Key Grafana encrypts the credentials in its database with.";
        nixos = {path, ...}: {services.grafana.settings.security.secret_key = "$__file{${path}}";};
      };
    };

    hostSettings =
      amanako.lib.listenOptions {
        name = "Grafana";
        port = 3000;
      }
      // {
        domain = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "host.tail000000.ts.net";
          description = ''
            Public hostname of this Grafana instance when exposed via
            Tailscale Serve. Sets the root URL Grafana generates absolute
            links under. Leave null when only accessing it directly.
          '';
        };
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.grafana;
        owner = "sys.grafana";
        name = "Grafana";
      })
    ];

    persistHost = {config, ...}: let
      dataDir = toString config.services.grafana.dataDir;
    in {
      directories = [
        {
          directory = dataDir;
          user = "grafana";
          group = "grafana";
          mode = "0700";
        }
      ];
    };

    nixos = {
      host,
      pkgs,
      ...
    }: let
      cfg = host.settings.sys.grafana;
      listener = amanako.lib.listenerOf cfg;
      nodeExporterFull = "${inputs.node-exporter-full.outPath}/prometheus/node-exporter-full.json";
      dashboards = pkgs.linkFarm "grafana-dashboards" [
        {
          name = "node-exporter-full.json";
          path = nodeExporterFull;
        }
      ];
    in {
      networking.firewall = amanako.lib.listenFirewall listener;

      systemd.services.grafana = {
        after = [
          "time-sync.target"
        ];
        wants = [
          "time-sync.target"
        ];
      };

      services.grafana = {
        enable = true;

        settings.server = {
          http_addr = listener.address;
          http_port = listener.port;
          root_url = lib.mkIf (cfg.domain != null) "https://${cfg.domain}/";
        };

        provision = {
          enable = true;
          datasources.settings.datasources = [
            {
              name = "Prometheus";
              type = "prometheus";
              uid = "prometheus";
              url = "http://${amanako.lib.listenHostPort (amanako.lib.connectTo (amanako.lib.listenerOf host.settings.sys.prometheus))}";
            }
          ];
          dashboards.settings.providers = [
            {
              name = "local";
              options.path = dashboards;
            }
          ];
        };
      };
    };
  };
}
