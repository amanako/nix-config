{
  den,
  lib,
  ...
}: {
  den.aspects.core.nix.fleet-caches = {
    description = ''
      Substitute from the binary caches other hosts in this flake serve
      (`binaryCaches` quirk, e.g. `sys.harmonia`), trusting their keys. A host
      never lists its own cache.
    '';

    includes = [
      den.policies.collect-binary-caches
    ];

    nixos = {
      host,
      binaryCaches,
      ...
    }: let
      caches =
        binaryCaches
        |> lib.filter (cache: cache.source.host.name != host.name)
        |> map (cache: cache.value);
    in
      lib.mkIf (caches != []) {
        nix.settings = {
          extra-substituters = caches |> map (cache: "${cache.url}?priority=${toString cache.priority}");
          extra-trusted-public-keys = caches |> map (cache: cache.publicKey) |> lib.unique;
          # A fleet cache runs on one of our own machines, which can be down or
          # out of reach (asleep, off the tailnet). Give up connecting quickly
          # instead of waiting minutes for curl's default; transfers from a
          # reachable cache are not limited.
          connect-timeout = lib.mkDefault 5;
        };
      };
  };
}
