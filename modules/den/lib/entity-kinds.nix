# `amanako.lib.checkEntityKinds`: finds aspects included by an entity that can't
# use them. Called by `basic.entity-kinds-checker` for every host.
#
# Which entity kinds an aspect is meant for is inferred from its own content,
# one aspect at a time (what it includes is checked separately):
#
# - only host content (`nixos`, `hostSettings`, host quirks, ...): hosts,
# - only user content (`hm`, `userSettings`, user quirks, ...): users,
# - both, none, or `provides.to-hosts`: either.
#
# `entityKinds = ["host"]` (or `"user"`, or both) on an aspect replaces the
# guess. It also silences the reports about content that doesn't apply.
#
# Content counts as present even when it is empty (`nixos = {}`).
{
  config,
  den,
  lib,
  ...
}: let
  kinds = ["host" "user"];

  classes = {
    host = ["nixos"];
    user = homeManagerClasses ++ ["user"];
  };

  homeManagerClasses = ["hm" "homeManager"];

  settings = {
    host = ["hostSettings" "hostSecrets"];
    user = ["userSettings"];
  };
in {
  den.reservedKeys = ["entityKinds"];

  # `included` holds, per entity kind, the aspects each entity includes itself:
  # `{host.<name> = ["core/nix/nh" ...]; user.<name> = [...];}`.
  #
  # Returns lists of `{entity; kind; aspect; keys;}`:
  # - `misplaced`: the aspect isn't meant for this kind of entity,
  # - `ignored`: a user includes an aspect whose host half (`keys`) never
  #   reaches the host, since the host doesn't include the aspect,
  # - `withoutHomeManager`: a user without Home Manager includes an aspect with
  #   Home Manager content.
  amanako.lib.checkEntityKinds = {
    included,
    # Names of the users without Home Manager.
    usersWithoutHomeManager ? [],
    # Overridden only by tests.
    aspects ? den.aspects // den.ful,
    quirks ? lib.attrNames den.quirks,
    quirkKinds ? config.amanako.quirkKinds,
  }: let
    kindOfQuirk = quirk:
      quirkKinds.${quirk}
      or (throw "The quirk `${quirk}` has no entity kind. Set `amanako.quirkKinds.${quirk}` to \"host\" or \"user\" next to its declaration.");
    quirksOf = quirks |> lib.groupBy kindOfQuirk;

    # What only applies in the scope of an entity of this kind. A host's
    # settings aren't here: they also cover the aspects its users include.
    scopedKeys = lib.genAttrs kinds (kind: classes.${kind} ++ quirksOf.${kind} or []);

    has = keys: node: keys |> lib.filter (key: node ? ${key});
    provides = target: node: (node.provides or {}) ? ${target};

    inferKinds = node: let
      found =
        kinds
        |> lib.filter (kind:
          has (scopedKeys.${kind} ++ settings.${kind}) node
          != []
          || (kind == "host" && provides "to-users" node));
    in
      if found == [] || provides "to-hosts" node
      then kinds
      else found;

    # Synthetic nodes (e.g. `<aspect>/to-hosts`) and inline includes aren't
    # aspects of their own.
    findAspect = path: let
      parts = lib.splitString "/" path;
      node = lib.attrByPath parts null aspects;
    in
      if lib.elem (lib.last parts) ["to-hosts" "to-users"] || !(builtins.isAttrs node)
      then null
      else node;

    inclusions =
      included
      |> lib.mapAttrsToList (kind:
        lib.mapAttrsToList (entity:
          lib.concatMap (path: let
            node = findAspect path;
          in
            lib.optional (node != null) {
              inherit entity kind path node;
            })))
      |> lib.flatten;

    hostPaths = included.host |> lib.attrValues |> lib.concatLists;

    report = inclusion: keys: {
      inherit (inclusion) entity kind;
      inherit keys;
      aspect = lib.replaceStrings ["/"] ["."] inclusion.path;
    };
  in {
    misplaced =
      inclusions
      |> lib.filter ({
        kind,
        node,
        ...
      }:
        !(lib.elem kind (node.entityKinds or (inferKinds node))))
      |> map (inclusion: let
        other = lib.head (lib.remove inclusion.kind kinds);
      in
        report inclusion (has (scopedKeys.${other} ++ settings.${other}) inclusion.node));

    ignored =
      inclusions
      |> lib.filter ({
        kind,
        path,
        node,
        ...
      }:
        kind
        == "user"
        && !(node ? entityKinds)
        && !(lib.elem path hostPaths)
        && lib.elem "user" (inferKinds node))
      |> lib.concatMap (inclusion: let
        keys = has scopedKeys.host inclusion.node;
      in
        lib.optional (keys != []) (report inclusion keys));

    withoutHomeManager =
      inclusions
      |> lib.filter ({
        entity,
        kind,
        node,
        ...
      }:
        kind
        == "user"
        && lib.elem entity usersWithoutHomeManager
        && !(node ? entityKinds)
        # Otherwise it is already in `misplaced`.
        && lib.elem "user" (inferKinds node))
      |> lib.concatMap (inclusion: let
        keys = has homeManagerClasses inclusion.node;
      in
        lib.optional (keys != []) (report inclusion keys));
  };
}
