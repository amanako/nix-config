{
  den,
  lib,
  ...
}: {
  den.quirks.prometheusMetrics = {
    description = "Prometheus metric endpoints for hosts.";

    type = lib.types.submodule {
      job = lib.mkOption {
        type = lib.types.str;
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
        lib.mkOption {
          type = lib.types.enum hosts;
          example = lib.head hosts;
          description = "Host for which metric is scraped for.";
        };

      port = lib.mkOption {
        type = lib.types.port;
        example = 8000;
        description = "Local port listening for this metric type.";
      };
    };
  };
}
