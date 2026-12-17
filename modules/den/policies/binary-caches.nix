{den, ...}: {
  # Every host's binary caches, with the host serving them. collectAll crosses
  # system boundaries, so an aarch64 cache reaches x86_64 hosts too.
  den.policies.collect-binary-caches = {host, ...}: let
    inherit (den.lib.policy) pipe;
  in [
    (
      pipe.from "binaryCaches"
      [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ]
    )
  ];
}
