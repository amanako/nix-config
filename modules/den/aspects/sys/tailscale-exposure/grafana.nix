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

    # The root URL Grafana generates absolute links under.
    extraNixos = {url, ...}: {
      services.grafana.settings.server.root_url = url;
    };
  };
}
