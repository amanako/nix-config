{
  den,
  mkTailscaleServe,
  ...
}: {
  den.aspects.sys.tailscale-serve.grafana = let
    localPort = 3003;
    localHost = "127.0.0.1";
  in
    mkTailscaleServe {
      name = "grafana";
      description = "Expose Grafana over the tailnet via Tailscale Serve with an automatically issued certificate.";
      includes = [
        den.aspects.security.tailscale
        den.aspects.sys.grafana
      ];
      port = 443;
      inherit localPort localHost;
      openFirewall = true;

      hostConflicts.assertions = [
        ({host, ...}: let
          cfg = host.settings.sys.grafana;
        in [
          {
            subject = [
              "tailscale-serve"
              "grafana"
            ];
            target = [
              "sys.grafana"
            ];
            assertion = cfg.domain != null;
            message = ''
              tailscale-serve.grafana: set `${host.name}.settings.sys.grafana.domain`
              so Tailscale Serve and Grafana agree on the public hostname.
            '';
          }
        ])
      ];

      extraNixos = {host, ...}: {
        services.grafana.settings.server = {
          http_addr = localHost;
          http_port = localPort;
        };
      };
    };
}
