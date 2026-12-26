{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  # Each side's records are read by the other one, on another host.
  amanako.quirkKinds = {
    ankiSyncServers = ["host"];
    ankiSyncUsers = ["user"];
  };

  den.quirks = {
    ankiSyncServers = {
      description = ''
        Anki sync servers a host runs. Published by `sys.anki-sync-server` for
        its `endpoint`, or by the exposure serving it, and collected from the
        whole fleet by `utilities.anki.fleet-sync`, which points the user's Anki
        at the one on the host they choose.
      '';

      type = types.submodule {
        options.url = mkOption {
          type = types.strMatching "https?://.+/";
          example = "https://anki.example.org/";
          description = "Base URL of the server, ending with a slash.";
        };
      };
    };

    ankiSyncUsers = {
      description = ''
        Users syncing Anki with one of the fleet's own servers. Published by
        `utilities.anki.fleet-sync` and collected from the whole fleet by
        `sys.anki-sync-server`, which gives those choosing it an account.
      '';

      type = types.submodule {
        options = {
          username = mkOption {
            # It names a directory on the server and ends at the first `:`.
            type = types.strMatching "[A-Za-z0-9_][A-Za-z0-9._-]*";
            example = "ana";
            description = ''
              Account name. A user on several hosts publishes it on each and
              shares one account between them.
            '';
          };

          server = mkOption {
            type = types.str;
            example = "homeserver";
            description = "Name of the host whose server the user chose.";
          };
        };
      };
    };
  };
}
