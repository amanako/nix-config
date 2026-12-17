{
  den,
  lib,
  ...
}: {
  den.aspects.security.ssh.peers = {
    description = ''
      SSH client aliases for every other host in the fleet, from the
      `sshPeers` records each host's aspects contribute.
    '';

    includes = [
      den.aspects.security.ssh
      den.policies.collect-ssh-peers
    ];

    hm = {
      host,
      sshPeers,
      ...
    }: let
      peers =
        sshPeers
        |> lib.filter (peer: peer.source.host.name != host.name)
        |> map (peer: {
          inherit (peer.value) alias address;
          host = peer.source.host.name;
          inherit (peer.source.host.settings.security.ssh) loginUser;
        });

      describe = peers: peers |> map (p: "${p.host} -> ${p.address}") |> lib.concatStringsSep ", ";

      repeated = groups: groups |> lib.filterAttrs (_: group: lib.length group > 1);
    in {
      # listToAttrs would keep the first of several records with one alias.
      assertions =
        peers
        |> lib.groupBy (p: p.alias)
        |> repeated
        |> lib.mapAttrsToList (alias: group: {
          assertion = false;
          message = "security.ssh.peers: the alias `${alias}` is published more than once (${describe group}). Each alias must name one address.";
        });

      warnings =
        peers
        |> lib.groupBy (p: "${p.host} ${p.address}")
        |> repeated
        |> lib.mapAttrsToList (_: group: "security.ssh.peers: ${(lib.head group).host} publishes ${(lib.head group).address} under several aliases (${group |> map (p: p.alias) |> lib.concatStringsSep ", "}).");

      programs.ssh.settings =
        peers
        |> map (p:
          lib.nameValuePair p.alias ({hostname = p.address;}
            // lib.optionalAttrs (p.loginUser != null) {user = p.loginUser;}))
        |> lib.listToAttrs;
    };
  };
}
