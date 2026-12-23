# Shared by the `persistHost` and `persistUser` quirks and their collectors:
#
# - `amanako.lib.persistenceType {where; directory; file; owner;}`: the type of
#   a quirk contribution, `directories` and `files`, each a path or an attrset
#   with an owner and a mode. `where` says what paths are relative to, the rest
#   are examples.
# - `amanako.lib.mergePersistence contributions`: the contributions as
#   impermanence takes them: concatenated, unset attributes dropped, duplicates
#   removed.
{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # A path, or an attrset naming it under `kind` ("directory" or "file").
  entry = {
    kind,
    where,
    example,
    owner,
  }:
    types.oneOf [
      types.str
      (types.submodule {
        options = {
          ${kind} = mkOption {
            type = types.str;
            inherit example;
            description = "Path to the ${kind}, ${where}.";
          };

          user = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = owner;
            description = "User to be used as the owner of the ${kind}.";
          };

          group = mkOption {
            type = types.nullOr types.str;
            default = null;
            example = owner;
            description = "Group to be used as the group of the ${kind}.";
          };

          mode = mkOption {
            type = types.nullOr (types.strMatching "[0-7]{3,4}");
            default = null;
            example = "0700";
            description = "Octal mode permissions of the ${kind}.";
          };
        };
      })
    ];

  sanitize = entry:
    if builtins.isAttrs entry
    then lib.filterAttrs (_: value: value != null) entry
    else entry;

  collect = contributions: key:
    contributions
    |> lib.concatMap (contribution: contribution.${key})
    |> map sanitize
    |> lib.unique;
in {
  amanako.lib = {
    persistenceType = {
      where,
      directory,
      file,
      owner,
    }:
      types.submodule {
        options = {
          directories = mkOption {
            type = types.listOf (entry {
              kind = "directory";
              example = directory;
              inherit where owner;
            });
            default = [];
            example = [directory];
            description = "List of strings or directory submodule to be used.";
          };

          files = mkOption {
            type = types.listOf (entry {
              kind = "file";
              example = file;
              inherit where owner;
            });
            default = [];
            example = [file];
            description = "List of strings or file submodule to be used.";
          };
        };
      };

    mergePersistence = contributions: lib.genAttrs ["directories" "files"] (collect contributions);
  };
}
