{
  den,
  lib,
  mkTailscaleServe,
  ...
}: {
  den.aspects.sys.tailscale-serve.forgejo = mkTailscaleServe {
    name = "forgejo";
    description = "Expose forgejo over the tailnet via Tailscale serve.";
    includes = [
      den.aspects.security.tailscale
      den.aspects.core.hardware
      den.aspects.sys.forgejo
    ];
    port = 1021;
    timeout = "60s";
    localPort = {cfg, ...}: cfg.listenPort;

    hostSettings = {host, ...}:
      {
        domain = lib.mkOption {
          type = lib.types.str;
          example = "host.tail000000.ts.net";
          description = "Tailscale domain name";
        };

        listenPort = lib.mkOption {
          type = lib.types.port;
          example = 8002;
          default = 8003;
          description = ''
            Port on localhost for forgejo to listen to.
          '';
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
      portSuffix = lib.optionalString (cfg.port != 443) ":${toString cfg.port}";
      isServer = host.settings.core.hardware.deviceType == "server";
    in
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
            HTTP_ADDR = "127.0.0.1";
            HTTP_PORT = cfg.listenPort;
          };
        };
      }
      // lib.optionalAttrs isServer {
        networking.firewall.interfaces.tailscale0.allowedTCPPorts = [2222];
        services.forgejo.settings.server = {
          START_SSH_SERVER = true;
          SSH_PORT = 2222;
        };
      };
  };
}
