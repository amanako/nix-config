{den, ...}: let
  inherit (den.lib.policy) pipe;
in {
  den.policies = {
    # Every host's restic server, for a client choosing one.
    collect-restic-servers = {host, ...}: [
      (pipe.from "resticServers" [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ])
    ];

    # The other direction: every host backing up, for the server it chose.
    collect-restic-clients = {host, ...}: [
      (pipe.from "resticClients" [
        (pipe.collectAll ({host, ...}: true))
        pipe.withProvenance
      ])
    ];

    # What aspects persist is what a backup needs, whether or not the host uses
    # impermanence. `pipe.as` leaves `persistHost` as it is for its own readers.
    backup-persisted-paths = {host, ...}: [
      (pipe.from "persistHost" [
        (pipe.transform (contribution: {
          persisted = true;
          paths =
            (contribution.directories |> map (entry: entry.directory or entry))
            ++ (contribution.files |> map (entry: entry.file or entry));
        }))
        (pipe.as "backupPaths")
      ])
    ];
  };
}
