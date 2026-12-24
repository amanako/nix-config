{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.quirks.ports = {
    description = ''
      Ports an aspect makes something listen on. Each contribution is a record
      (or a list of records); `basic.ports-collector` fails the build when two
      claims on one host share a port and transport and their scopes overlap:
      the same scope, or either of them `any`.
    '';

    type = types.submodule {
      options = {
        port = mkOption {
          type = types.port;
          example = 8003;
          description = "Port the aspect claims.";
        };

        scope = mkOption {
          type = types.enum ["local" "tailnet" "any"];
          example = "tailnet";
          description = ''
            Addresses the listener binds: `local` for 127.0.0.1 only,
            `tailnet` for the host's Tailscale address (Tailscale Serve and
            Funnel), `any` for every address (0.0.0.0), which overlaps both.
          '';
        };

        transport = mkOption {
          type = types.enum ["tcp" "udp"];
          default = "tcp";
          description = "Transport protocol the port is claimed for.";
        };

        owner = mkOption {
          type = types.str;
          example = "sys.cloudflared.forgejo";
          description = "Attribute path of the claiming aspect under `den.aspects`, named in conflict messages.";
        };

        description = mkOption {
          type = types.str;
          example = "Forgejo HTTP on 127.0.0.1";
          description = "What listens on the port.";
        };
      };
    };
  };
}
