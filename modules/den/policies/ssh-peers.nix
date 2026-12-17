{den, ...}: {
  # Every host's sshPeers records, with the host they came from, for a user's
  # SSH client. collectAll crosses system boundaries (x86_64 to aarch64).
  den.policies.collect-ssh-peers = {
    host,
    user,
    ...
  }: let
    inherit (den.lib.policy) pipe;
  in [
    (
      pipe.from "sshPeers"
      [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ]
    )
  ];
}
