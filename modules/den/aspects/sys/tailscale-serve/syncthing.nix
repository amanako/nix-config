{
  den,
  lib,
  mkTailscaleServe,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.tailscale-serve.syncthing = mkTailscaleServe {
    name = "syncthing";
    description = "Expose the Syncthing web UI over the tailnet via Tailscale Serve.";
    includes = [
      den.aspects.security.tailscale
      den.aspects.sys.syncthing.book-serve
    ];
    port = 8445;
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
