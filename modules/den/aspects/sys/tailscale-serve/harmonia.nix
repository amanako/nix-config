{
  den,
  mkTailscaleServe,
  ...
}: {
  den.aspects.sys.tailscale-serve.harmonia = mkTailscaleServe {
    name = "harmonia";
    description = "Expose the Harmonia binary cache over the tailnet via Tailscale Serve.";
    includes = [
      den.aspects.security.tailscale
      den.aspects.sys.harmonia
    ];
    port = 8080;
    proto = "tcp";
    # Raw TCP forwarder: this is *not* TLS-terminated by Serve (TLS is only
    # offered on 443/8443/10000, which are taken by Grafana and Pi-hole).
    # Harmonia is still only reachable over the tailnet, and Tailscale's
    # WireGuard encrypts it, so the substituter URL stays plain http://.
    localProto = "tcp";
    localPort = {host, ...}: host.settings.sys.harmonia.port;
  };
}
