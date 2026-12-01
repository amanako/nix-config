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
  den.aspects.sys.tailscale-serve.pi-hole = mkTailscaleServe {
    name = "pi-hole";
    serviceName = "tailscale-serve-pihole";
    description = "Expose the Pi-hole web interface over the tailnet via Tailscale Serve with an automatically issued certificate.";
    includes = [
      den.aspects.security.tailscale
      den.aspects.security.pi-hole
    ];
    port = 8443;
    localPort = {host, ...}: host.settings.security.pi-hole.webPort;
    openFirewall = true;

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
