{den, ...}: let
  inherit (den.lib.policy) pipe;
in {
  den.policies = {
    # Everyone in the fleet syncing with its own Anki server, for that server.
    # The predicate names `user`, so it selects user scopes on every host;
    # `pipe.expose` would only reach each user's own host.
    collect-anki-sync-users = {host, ...}: [
      (pipe.from "ankiSyncUsers" [
        (pipe.collectAll ({user, ...}: true))
      ])
    ];

    # The other direction: every host's Anki sync server, for a user's Anki.
    collect-anki-sync-servers = {
      host,
      user,
      ...
    }: [
      (pipe.from "ankiSyncServers" [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ])
    ];
  };
}
