{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  # Read through `provides.to-hosts`, from which the kind isn't inferred.
  amanako.quirkKinds.backupExcludeUser = ["user"];

  den.quirks = {
    backupPaths = {
      description = ''
        Paths of a host worth backing up. Aspects declare what they need across
        reboots in `persistHost`, from which the `backup-persisted-paths` policy
        derives records here, with or without impermanence. Contribute directly
        only for data that isn't persisted, such as a separate disk.
      '';

      type = types.submodule {
        options = {
          paths = mkOption {
            type = types.listOf (types.strMatching "/.*");
            default = [];
            example = ["/mnt/photos"];
            description = "Absolute paths, as services see them.";
          };

          persisted = mkOption {
            type = types.bool;
            default = false;
            internal = true;
            description = "Whether the paths come from `persistHost`, so impermanence keeps them in `persistenceDir`.";
          };
        };
      };
    };

    backupExcludeHost = {
      description = ''
        Host paths not worth backing up, by the aspect persisting them: data
        that can be recreated, or is a backup itself.
      '';

      type = types.submodule {
        options.paths = mkOption {
          type = types.listOf (types.strMatching "/.*");
          default = [];
          example = ["/var/lib/prometheus2"];
          description = "Absolute paths, or restic patterns starting with one.";
        };
      };
    };

    backupExcludeUser = {
      description = ''
        A user's paths not worth backing up, by the aspect persisting them.
        Caches and trash are always left out.
      '';

      type = types.submodule {
        options.paths = mkOption {
          type = types.listOf (types.strMatching "[^/].*");
          default = [];
          example = ["Downloads"];
          description = "Paths relative to the home directory, or restic patterns starting with one.";
        };
      };
    };
  };
}
