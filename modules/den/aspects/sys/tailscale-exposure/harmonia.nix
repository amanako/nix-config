{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.harmonia = amanako.lib.mkTailscaleExposureAspect {
    name = "harmonia";
    includes = [den.aspects.sys.harmonia];
    outwardPort = 8080;
    proto = "tcp";
    # Raw TCP forwarder: this is *not* TLS-terminated by Serve (TLS is only
    # offered on 443/8443/10000, which are taken by Grafana and Pi-hole).
    # Harmonia is still only reachable over the tailnet, and Tailscale's
    # WireGuard encrypts it, so the substituter URL stays plain http://.
    localProto = "tcp";
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.harmonia;
  };
}
