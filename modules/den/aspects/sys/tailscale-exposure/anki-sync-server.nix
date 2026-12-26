{
  den,
  lib,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.anki-sync-server =
    amanako.lib.mkTailscaleExposureAspect {
      name = "anki-sync-server";
      includes = [den.aspects.sys.anki-sync-server];
      outwardPort = 8446;
      listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.anki-sync-server;
    }
    // {
      # Where users find the server, unless it names a URL itself.
      ankiSyncServers = {host, ...}:
        lib.optional (host.settings.sys.anki-sync-server.endpoint == null) {
          url = amanako.lib.tailscaleExposureUrl {
            inherit host;
            name = "anki-sync-server";
            port = host.settings.sys.tailscale-exposure.anki-sync-server.outwardPort;
          };
        };
    };
}
