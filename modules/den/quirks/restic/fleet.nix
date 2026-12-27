{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  # Until the client reads it.
  amanako.quirkKinds.resticServers = ["host"];

  # Each side's records are read by the other one, on another host.
  den.quirks = {
    resticServers = {
      description = ''
        Restic servers a host runs. Published by `sys.restic.server` for its
        `endpoint`, or by the exposure serving it, and collected from the whole
        fleet by `sys.restic.client`, which backs up to the one on the host it
        chose.
      '';

      type = types.submodule {
        options.url = mkOption {
          type = types.strMatching "https?://.+/";
          example = "https://backup.example.org/";
          description = "Base URL of the server, ending with a slash.";
        };
      };
    };

    resticClients = {
      description = ''
        Hosts backing up to one of the fleet's restic servers. Published by
        `sys.restic.client` and collected from the whole fleet by
        `sys.restic.server`, which gives those choosing it an account named after
        the host.
      '';

      type = types.submodule {
        options = {
          server = mkOption {
            type = types.str;
            example = "homeserver";
            description = "Name of the host whose server the client chose.";
          };

          passwordHash = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = "$2b$08$qBjLnLRTNRnVOAssqRzr/Ow0hIOgudDLiFjLGAazHneRhOyoBMWa6";
            description = "Bcrypt hash of the password the client logs in with. Null while it has none, so it gets no account yet.";
          };
        };
      };
    };
  };
}
