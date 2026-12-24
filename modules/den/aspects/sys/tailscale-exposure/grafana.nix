{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.grafana = amanako.lib.mkTailscaleExposureAspect {
    name = "grafana";
    includes = [den.aspects.sys.grafana];
    outwardPort = 443;
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.grafana;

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
  };
}
