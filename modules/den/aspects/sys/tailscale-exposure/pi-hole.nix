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
  den.aspects.sys.tailscale-exposure.pi-hole = amanako.lib.mkTailscaleExposureAspect {
    name = "pi-hole";
    includes = [den.aspects.security.pi-hole];
    outwardPort = 8443;
    listener = {host, ...}: amanako.lib.listenerOf' "web" host.settings.security.pi-hole;

    hostSettings = {
      domain = mkOption {
        type = types.str;
        example = "host.tail000000.ts.net";
        description = ''
          Tailnet hostname of this Pi-hole instance, used as Pi-hole's
          `webserver.domain` so the dashboard redirects and API calls agree with
          the URL served by Tailscale.
        '';
      };
    };

    extraNixos = {cfg, ...}: {
      services.pihole-web.hostName = cfg.domain;
    };
  };
}
