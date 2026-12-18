{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.schema.user = {
    host,
    config,
    ...
  }: {
    options = {
      isPrimaryUser = mkOption {
        type = types.bool;
        example = true;
        description = ''
          Whether this user is a primary user of the system.
          This option must be configured since an assertion fails.
        '';
      };

      repoRoot = mkOption {
        type = types.nullOr types.path;
        default = host.repoRoot;
        example = "/home/user/nix-config";
        description = ''
          Root folder of repository where flake resides. Corresponding option of `host.repoRoot`.
          Optional; inherits `host.repoRoot` by default, which may be null while unset.
          Read-only unless `isPrimaryUser` is true, so only a primary user can override the host value.
          Set it (on the host or here) when included aspects need to read files from the repository.
        '';
        readOnly = !config.isPrimaryUser;
      };

      # On the schema and not in `security.sops-user`, since a user can manage
      # a host's secrets without having secrets of their own.
      sops = {
        agePublicKey = mkOption {
          type = types.nullOr (types.strMatching "age1[0-9a-z]+");
          default = null;
          example = "age19l5w7et4mzeunr6xl33aa9yapm4n70uapljcjv7q44qf3m365seqa4yprr";
          description = ''
            Public half of the user's age key. Secrets of the user, and of hosts
            they are a primary user of, are encrypted for it (see `.sops.yaml`).
            Print it with `age-keygen -y <key file>`.
          '';
        };

        managesServers = mkOption {
          type = types.bool;
          default = false;
          example = true;
          description = ''
            Whether this primary user can also decrypt the secrets of every host
            whose `core.hardware.deviceType` is `server`, such as a machine only
            reached over SSH.
          '';
        };
      };
    };
  };
}
