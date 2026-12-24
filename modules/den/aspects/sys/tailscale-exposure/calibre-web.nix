{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.calibre-web = amanako.lib.mkTailscaleExposureAspect {
    name = "calibre-web";
    includes = [den.aspects.sys.calibre-web];
    outwardPort = 8444;
    localPort = {host, ...}: host.settings.sys.calibre-web.listenPort;
    openFirewall = true;
  };
}
