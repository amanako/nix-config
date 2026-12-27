{
  den,
  lib,
  amanako,
  ...
}: {
  den.aspects.sys.tailscale-exposure.restic-server =
    amanako.lib.mkTailscaleExposureAspect {
      name = "restic-server";
      includes = [den.aspects.sys.restic.server];
      outwardPort = 8200;
      proto = "tcp";
      # A raw TCP forwarder, like Harmonia's: WireGuard encrypts it, and restic
      # encrypts the backups themselves.
      localProto = "tcp";
      listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.restic.server;
    }
    // {
      # Where other hosts find the server, by its MagicDNS name, unless it names
      # a URL itself.
      resticServers = {host, ...}:
        lib.optional (host.settings.sys.restic.server.endpoint == null) {
          url = "http://${host.hostName}:${toString host.settings.sys.tailscale-exposure.restic-server.outwardPort}/";
        };
    };
}
