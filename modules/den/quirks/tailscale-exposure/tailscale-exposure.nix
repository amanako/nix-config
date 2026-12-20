{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.tailscaleExposure = "host";

  den.quirks.tailscaleExposure = {
    description = ''
      Tailscale exposure registrations for a host. Each contribution is an
      attrset (or list of attrsets) with `port`, `proto`, `mode`, `service`, and
      `aspectPath`, used by the collector to validate that no two services claim
      the same outward port on the same host.
    '';

    type = types.submodule {
      options = {
        port = mkOption {
          type = types.port;
          example = 443;
          description = "Outward tailnet port claimed by the service.";
        };

        proto = mkOption {
          type = types.enum ["http" "https" "tcp" "tls-terminated-tcp"];
          default = "https";
          description = "Protocol Tailscale serves the port with.";
        };

        mode = mkOption {
          type = types.enum ["serve" "funnel"];
          default = "serve";
          description = "Whether the port is exposed to the tailnet only (`serve`) or publicly (`funnel`).";
        };

        service = mkOption {
          type = types.str;
          example = "tailscale-serve-harmonia";
          description = "Name of the systemd service exposing the port.";
        };

        aspectPath = mkOption {
          type = types.listOf types.str;
          example = ["sys" "tailscale-exposure" "harmonia"];
          description = "Attribute path of the aspect registering the exposure.";
        };
      };
    };
  };
}
