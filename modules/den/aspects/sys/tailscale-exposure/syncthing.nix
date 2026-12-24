{
  den,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.syncthing = amanako.lib.mkTailscaleExposureAspect {
    name = "syncthing";
    includes = [den.aspects.sys.syncthing.book-serve];
    outwardPort = 8445;
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.syncthing.book-serve;
  };
}
