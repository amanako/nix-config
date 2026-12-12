{den, ...}: {
  den.policies.collect-prometheus-metrics = _: let
    inherit (den.lib.policy) pipe;
  in [
    (
      pipe.from "prometheusMetrics"
      [(pipe.collectAll ({host, ...}: host != null))]
    )
  ];
}
