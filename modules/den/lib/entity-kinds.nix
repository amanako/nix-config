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
# What counts as content of a kind is declared with `amanako.entityKinds.<kind>`
# next to the kind's schema, and the kind of a quirk with `amanako.quirkKinds`.
#
# Content counts as present even when it is empty (`nixos = {}`).
{
  config,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  allAspects = den.aspects // den.ful;
  allQuirks = lib.attrNames den.quirks;
in {
  options.amanako.entityKinds = mkOption {
    type = types.attrsOf (types.submodule {
      options = {
        classes = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["nixos" "darwin"];
          description = "Classes of which each entity of the kind receives some, as told by `receives`.";
        };

        receives = mkOption {
          type = types.functionTo (types.listOf types.str);
          example = lib.literalExpression "host: [host.class]";
          description = "The ones of `classes` that a given entity receives.";
        };

        sharedClasses = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["os"];
          description = "Classes every entity of the kind receives.";
        };

        settingsKeys = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["hostSettings"];
          description = "Reserved aspect keys declaring settings of the kind.";
        };
      };
    });
    default = {};
    description = "What aspects can contain for each kind of entity, set next to the kind's schema.";
  };

  config = {
    den.reservedKeys = ["entityKinds"];

    amanako.lib = {
      # `entities` are the entities to check, each with the aspects it includes
      # itself: `{name; kind; includes = ["core/nix/nh" ...]; receives; parent;}`.
      # `receives` are its classes, and `parent` is the entity it belongs to.
      #
      # Returns lists of `{entity; kind; aspect; keys;}`:
      # - `misplaced`: the aspect isn't meant for this kind of entity,
      # - `ignored`: the entity includes an aspect with content for its parent
      #   (`keys`), which never gets there, since the parent doesn't include it,
      # - `unreceived`: the entity receives none of the classes (`keys`) the aspect
      #   has for its kind, e.g. `hm` for a user without Home Manager.
      checkEntityKinds = {
        entities,
        # Overridden only by tests.
        aspects ? allAspects,
        entityKinds ? config.amanako.entityKinds,
        quirks ? allQuirks,
        quirkKinds ? config.amanako.quirkKinds,
      }: let
        kinds = lib.attrNames entityKinds;

        kindOfQuirk = quirk:
          quirkKinds.${quirk}
          or (throw "The quirk `${quirk}` has no entity kind. Set `amanako.quirkKinds.${quirk}` to one of ${toString kinds} next to its declaration.");

        quirksOf = lib.genAttrs kinds (kind: quirks |> lib.filter (quirk: kindOfQuirk quirk == kind));

        contentKeys =
          entityKinds
          |> lib.mapAttrs (kind: {
            classes,
            sharedClasses,
            settingsKeys,
            ...
          }:
            classes ++ sharedClasses ++ settingsKeys ++ quirksOf.${kind});

        has = keys: node: keys |> lib.filter (key: node ? ${key});
        provides = target: node: (node.provides or {}) ? ${target};

        inferKinds = node: let
          found =
            kinds
            |> lib.filter (kind:
              has contentKeys.${kind} node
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
          entities
          |> lib.concatMap (entity:
            entity.includes
            |> lib.concatMap (path: let
              node = findAspect path;
            in
              lib.optional (node != null) {inherit entity path node;}));

        # Content of an aspect meant for this kind of entity, without `entityKinds`.
        unmarked =
          inclusions
          |> lib.filter ({
            entity,
            node,
            ...
          }:
            !(node ? entityKinds) && lib.elem entity.kind (inferKinds node));

        report = inclusion: keys: {
          entity = inclusion.entity.name;
          inherit (inclusion.entity) kind;
          inherit keys;
          aspect = lib.replaceStrings ["/"] ["."] inclusion.path;
        };

        # Reports the inclusions for which `keysOf` finds any.
        reportKeys = keysOf:
          lib.concatMap (inclusion: let
            keys = keysOf inclusion;
          in
            lib.optional (keys != []) (report inclusion keys));
      in {
        misplaced =
          inclusions
          |> lib.filter ({
            entity,
            node,
            ...
          }:
            !(lib.elem entity.kind (node.entityKinds or (inferKinds node))))
          |> map (inclusion:
            report inclusion (kinds
              |> lib.remove inclusion.entity.kind
              |> lib.concatMap (kind: has contentKeys.${kind} inclusion.node)));

        # The parent's settings don't count: they also cover the aspects its
        # children include.
        ignored =
          unmarked
          |> reportKeys ({
            entity,
            path,
            node,
          }: let
            parent = entity.parent or null;
          in
            lib.optionals (parent != null && !(lib.elem path parent.includes)) (
              has (parent.receives ++ entityKinds.${parent.kind}.sharedClasses ++ quirksOf.${parent.kind}) node
            ));

        unreceived =
          unmarked
          |> reportKeys ({
            entity,
            node,
            ...
          }: let
            present = has entityKinds.${entity.kind}.classes node;
          in
            lib.optionals (lib.intersectLists present entity.receives == []) present);
      };
    };
  };
}
