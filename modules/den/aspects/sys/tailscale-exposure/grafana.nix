{
  den,
  amanako,
  ...
}: let
  localPort = 3000;
  localHost = "127.0.0.1";
in {
  den.aspects.sys.tailscale-exposure.grafana = amanako.lib.mkTailscaleExposureAspect {
    name = "grafana";
    includes = [den.aspects.sys.grafana];
    outwardPort = 443;
    inherit localPort localHost;
    openFirewall = true;

    hostConflicts.assertions = [
      ({host, ...}: let
        cfg = host.settings.sys.grafana;
      in [
        {
          subject = [
            "tailscale"
            "grafana"
          ];
          target = [
            "sys.grafana"
          ];
          assertion = cfg.domain != null;
          message = ''
            tailscale.grafana: set `${host.name}.settings.sys.grafana.domain`
            so Tailscale Serve and Grafana agree on the public hostname.
          '';
        }
      ])
    ];

    extraNixos = {
      services.grafana.settings.server = {
        http_addr = localHost;
        http_port = localPort;
      };
    };
  };
}
