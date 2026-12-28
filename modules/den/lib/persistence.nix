# Shared by the `persistHost` and `persistUser` quirks and their collectors:
#
# - `amanako.lib.persistenceType {where; directory; file; owner;}`: the type of
#   a quirk contribution, `directories` and `files`, each a path or an attrset
#   with an owner and a mode. `where` says what paths are relative to, the rest
#   are examples.
# - `amanako.lib.mergePersistence name contributions`: the contributions of the
#   quirk `name` as impermanence takes them, `{directories; files;}` in the order
#   first named, plus `assertions`. The entries for one path are merged with
#   `amanako.lib.strictMerge`, so a plain path and one with a `mode` agree, and
#   two different modes (or owners) for the same path fail, naming the path,
#   instead of reaching impermanence as two entries.
{
  config,
  lib,
  ...
}: let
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

  # The entries of `list` ("directories"), naming their path under `kind`.
  collect = name: contributions: list: kind: let
    entries = contributions |> lib.concatMap (contribution: contribution.${list});

    pathOf = entry:
      if builtins.isAttrs entry
      then entry.${kind}
      else entry;

    # What the entry sets besides its path; unset attributes are null.
    attrsOf = entry:
      if builtins.isAttrs entry
      then removeAttrs (entry |> lib.filterAttrs (_: value: value != null)) [kind]
      else {};

    merged =
      entries
      |> map (entry: {${pathOf entry} = attrsOf entry;})
      |> config.amanako.lib.strictMerge {name = "${name}.${list}";};

    toEntry = path: let
      attrs = merged.value.${path} or {};
    in
      if attrs == {}
      then path
      else attrs // {${kind} = path;};
  in {
    value = entries |> map pathOf |> lib.unique |> map toEntry;
    inherit (merged) assertions;
  };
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

    mergePersistence = name: contributions: let
      directories = collect name contributions "directories" "directory";
      files = collect name contributions "files" "file";
    in {
      directories = directories.value;
      files = files.value;
      assertions = directories.assertions ++ files.assertions;
    };
  };
}
