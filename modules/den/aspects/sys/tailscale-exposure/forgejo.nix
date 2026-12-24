{
  den,
  lib,
  amanako,
  ...
}: let
  exposure = amanako.lib.mkTailscaleExposureAspect {
    name = "forgejo";
    includes = [
      den.aspects.core.hardware
      den.aspects.sys.forgejo
    ];
    outwardPort = 1021;
    timeout = "60s";
    listener = {host, ...}: amanako.lib.listenerOf host.settings.sys.forgejo;

    # Both exposures set Forgejo's DOMAIN and ROOT_URL, which can only name
    # one of them.
    hostConflicts.assertions = [
      ({host, ...}: [
        {
          target = ["sys.tailscale-exposure.forgejo"];
          subject = ["sys.cloudflared.forgejo"];
          assertion = !(amanako.lib.includesAspect {inherit host;} den.aspects.sys.cloudflared.forgejo);
          message = ''
            sys.tailscale-exposure.forgejo: ${host.name} also includes sys.cloudflared.forgejo.
            Forgejo has one domain and root URL, so expose it through only one of them.
          '';
        }
      ])
    ];

    hostSettings = {host, ...}:
      {
        domain = lib.mkOption {
          type = lib.types.str;
          example = "host.tail000000.ts.net";
          description = "Tailscale domain name";
        };
      }
      // lib.optionalAttrs (host.settings.core.hardware.deviceType == "server") {
        sshPort = lib.mkOption {
          type =
            (lib.types.addCheck lib.types.port (p: p != 22))
            // {
              description = "TCP port other than 22";
            };
          example = 2022;
          default = 2222;
          description = ''
            Port to start the builtin server on since tailscale is set to use ssh when device is of type server.
            Since port 22 is taken by tailscale in this state and can't be used by sshd, anything other than that not already taken will suffice.
          '';
        };
      };

    extraNixos = {
      host,
      cfg,
      ...
    }: let
      portSuffix = lib.optionalString (cfg.outwardPort != 443) ":${toString cfg.outwardPort}";
      isServer = host.settings.core.hardware.deviceType == "server";
    in
      lib.recursiveUpdate
      {
        services.forgejo.settings = {
          session = {
            COOKIE_SECURE = true;
            # Avoid collision with other services running on tailscale when serving over tailsclae.
            # Not necessary when only running forgejo but harmless.
            COOKIE_NAME = "forgejo_session";
          };

          server = {
            DOMAIN = cfg.domain;
            ROOT_URL = "https://${cfg.domain}${portSuffix}/";
          };
        };
      }
      (lib.optionalAttrs isServer {
        services.forgejo.settings.server = {
          START_SSH_SERVER = true;
          SSH_PORT = cfg.sshPort;
        };
      });
  };
in {
  den.aspects.sys.tailscale-exposure.forgejo =
    exposure
    // {
      # On servers Forgejo also starts its built-in SSH server, which listens
      # on every address.
      ports = {host, ...} @ args:
        exposure.ports args
        ++ lib.optional (host.settings.core.hardware.deviceType == "server") {
          port = host.settings.sys.tailscale-exposure.forgejo.sshPort;
          scope = "any";
          owner = "sys.tailscale-exposure.forgejo";
          description = "Forgejo's built-in SSH server";
        };
    };
}
