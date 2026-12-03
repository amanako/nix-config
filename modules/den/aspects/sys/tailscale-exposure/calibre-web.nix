{
  den,
  mkTailscaleExposure,
  ...
}: {
  den.aspects.sys.tailscale-exposure.calibre-web = mkTailscaleExposure {
    name = "calibre-web";
    includes = [den.aspects.sys.calibre-web];
    port = 8444;
    localPort = {host, ...}: host.settings.sys.calibre-web.listenPort;
    openFirewall = true;
  };
}
