{
  den,
  lib,
  amanako,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.tailscale-exposure.syncthing = amanako.lib.mkTailscaleExposureAspect {
    name = "syncthing";
    includes = [den.aspects.sys.syncthing.book-serve];
    outwardPort = 8445;
    localPort = {cfg, ...}: cfg.listenPort;
    openFirewall = true;

    hostSettings = {
      listenPort = mkOption {
        type = types.port;
        default = 8384;
        description = "Local port for Syncthing to listen on.";
      };
    };
  };
}
