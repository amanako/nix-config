{
  den,
  lib,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.grafana = amanako.lib.mkTailscaleExposureAspect {
    name = "grafana";
    includes = [den.aspects.sys.grafana];
    outwardPort = 443;
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.grafana;

    hostSettings.domain = lib.mkOption {
      type = lib.types.str;
      example = "host.tail000000.ts.net";
      description = ''
        Tailnet hostname Grafana is served at. Sets the root URL Grafana
        generates absolute links under.
      '';
    };

    extraNixos = {cfg, ...}: let
      portSuffix = lib.optionalString (cfg.outwardPort != 443) ":${toString cfg.outwardPort}";
    in {
      services.grafana.settings.server.root_url = "https://${cfg.domain}${portSuffix}/";
    };
  };
}
