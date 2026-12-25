{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.pi-hole = amanako.lib.mkTailscaleExposureAspect {
    name = "pi-hole";
    includes = [den.aspects.security.pi-hole];
    outwardPort = 8443;
    listener = {host, ...}: amanako.lib.listenerOf' "web" host.settings.security.pi-hole;

    # Pi-hole's `webserver.domain`, so the dashboard's redirects and API calls
    # agree with the URL Tailscale serves.
    extraNixos = {domain, ...}: {
      services.pihole-web.hostName = domain;
    };
  };
}
