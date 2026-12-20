{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.persistHost = "host";

  den.quirks.persistHost = let
    availablePaths = ["directory" "file"];

    mkPersistentStorageDirPath = path:
      types.submodule {
        options = let
          name =
            if availablePaths |> lib.elem path
            then path
            else throw "${path} can't be called on mkPersistentStorageDirPath";
        in {
          ${name} = mkOption {
            type = types.str;
            example = "/var/lib" + (lib.optionalString (path == "file") "/file.txt");
            description = "Path to the ${path} absolute or relative to root.";
          };

          user = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = "root";
            description = "User to be used as the owner of the ${path}.";
          };

          group = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = "root";
            description = "Group to be used as the group of the ${path}.";
          };

          mode = mkOption {
            type = types.nullOr (types.strMatching "[0-7]{3,4}");
            default = null;
            example = "0700";
            description = "Octal mode permissions of the ${path}.";
          };
        };
      };
  in {
    description = "Host files and directories to persist across reboots.";

    type = types.submodule {
      options = {
        directories = mkOption {
          type = types.listOf (types.oneOf [types.str (mkPersistentStorageDirPath "directory")]);
          default = [];
          description = "List of strings or directory submodule to be used.";
          example = ["/var/lib/nixos"];
        };

        files = mkOption {
          type = types.listOf (types.oneOf [types.str (mkPersistentStorageDirPath "file")]);
          default = [];
          description = "List of strings or file submodule to be used.";
          example = ["/etc/machine-id"];
        };
      };
    };
  };
}
