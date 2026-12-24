{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.calibre-web = amanako.lib.mkTailscaleExposureAspect {
    name = "calibre-web";
    includes = [den.aspects.sys.calibre-web];
    outwardPort = 8444;
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.calibre-web;
  };
}
