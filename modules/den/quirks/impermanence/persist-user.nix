{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.persistUser = "user";

  den.quirks.persistUser = let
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
            example = "Documents" + (lib.optionalString (path == "file") "/files.txt");
            description = "Path to the ${path} relative to home folder.";
          };

          user = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = "user";
            description = "User to be used as the owner of the ${path}.";
          };

          group = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = "group";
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
    description = "User files and directories to persist across reboots.";

    type = types.submodule {
      options = {
        directories = mkOption {
          type = types.listOf (types.oneOf [types.str (mkPersistentStorageDirPath "directory")]);
          default = [];
          description = "List of strings or directory submodule to be used.";
          example = ["Documents"];
        };

        files = mkOption {
          type = types.listOf (types.oneOf [types.str (mkPersistentStorageDirPath "file")]);
          default = [];
          description = "List of strings or file submodule to be used.";
          example = ["Documents/myfile.txt"];
        };
      };
    };
  };
}
