{
  amanako,
  den,
  lib,
  ...
}: {
  den.aspects.security.ssh.with-peers = {
    description = ''
      SSH client aliases for every other host in the fleet with an SSH server
      (`security.ssh`, or one of a service like `sys.forgejo.with-ssh`), from the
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
        # Aspects publish an address whether or not the host has a server. Only
        # the records of services with their own name a user.
        |> lib.filter (peer:
          peer.value.user
          != null
          || amanako.lib.includesAspect {inherit (peer.source) host;} den.aspects.security.ssh)
        |> map (peer: {
          inherit (peer.value) alias address port;
          host = peer.source.host.name;
          user =
            if peer.value.user != null
            then peer.value.user
            else peer.source.host.settings.security.ssh.loginUser;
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
          message = "security.ssh.with-peers: the alias `${alias}` is published more than once (${describe group}). Each alias must name one address.";
        });

      warnings =
        peers
        |> lib.groupBy (p: "${p.host} ${p.address} ${toString p.port}")
        |> repeated
        |> lib.mapAttrsToList (_: group: "security.ssh.with-peers: ${(lib.head group).host} publishes ${(lib.head group).address} under several aliases (${group |> map (p: p.alias) |> lib.concatStringsSep ", "}).");

      programs.ssh.settings =
        peers
        |> map (p:
          lib.nameValuePair p.alias ({hostname = p.address;}
            // lib.optionalAttrs (p.port != null) {inherit (p) port;}
            // lib.optionalAttrs (p.user != null) {inherit (p) user;}))
        |> lib.listToAttrs;
    };
  };
}
