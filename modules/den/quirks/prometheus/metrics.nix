{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.prometheusMetrics = "host";

  den.quirks.prometheusMetrics = {
    description = "Prometheus metric endpoints for hosts.";

    type = types.submodule {
      options = {
        job = mkOption {
          type = types.str;
          example = "node";
          description = "Job this host has. All of quirk data with same jobs are grouped together.";
        };

        host = let
          hosts =
            den.hosts
            |> lib.concatMapAttrs (_arch: hosts: hosts)
            |> lib.attrNames
            |> lib.unique;
        in
          mkOption {
            type = lib.types.enum hosts;
            example = lib.head hosts;
            description = "Host for which metric is scraped for.";
          };

        port = mkOption {
          type = types.port;
          example = 8000;
          description = "Local port listening for this metric type.";
        };
      };
    };
  };
}
