{
  den,
  mkTailscaleServe,
  ...
}: {
  den.aspects.sys.tailscale-serve.calibre-web = mkTailscaleServe {
    name = "calibre-web";
    description = "Expose Calibre-Web over the tailnet via Tailscale Serve.";
    includes = [
      den.aspects.security.tailscale
      den.aspects.sys.calibre-web
    ];
    port = 8444;
    localPort = {host, ...}: host.settings.sys.calibre-web.listenPort;
    openFirewall = true;
  };
}
