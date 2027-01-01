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
# next to the kind's schema. The kind of a quirk is that of the class lambdas
# taking it as an argument, unless `amanako.quirkKinds` overrides it.
#
# Content counts as present even when it is empty (`nixos = {}`).
#
# `partOf = den.aspects.<path>` marks an internal part of another aspect, such as
# the collector of its quirk: it is only for that aspect to include. `._` of
# the group they are in is fine, as it includes both.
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
  inherit (den.lib.aspects.fx.keyClassification) isStructuralKey;

  allAspects = den.aspects // den.ful;
  allQuirks = lib.attrNames den.quirks;

  # The quirks taken as an argument by any class lambda, as `{quirk; kind;}`.
  # Lambdas in `provides` are left out: they run for another entity than the one
  # including the aspect.
  quirkReaders = {
    entityKinds,
    aspects,
    quirks,
  }: let
    # Den wraps class content and keeps what was written in `__contentValues`.
    argsOf = content:
      (
        if builtins.isFunction content
        then [content]
        else content.__contentValues or [] |> map (definition: definition.value or definition)
      )
      |> lib.filter builtins.isFunction
      |> lib.concatMap (lambda: lib.attrNames (lib.functionArgs lambda));

    isAspect = name: value:
      builtins.isAttrs value
      && !(isStructuralKey name)
      && !(lib.elem name ["to-hosts" "to-users"])
      && !(den.classes ? ${name})
      && !(lib.elem name quirks);

    readersIn = node:
      (entityKinds
        |> lib.mapAttrsToList (kind: {
          classes,
          sharedClasses,
          ...
        }:
          classes
          ++ sharedClasses
          |> lib.concatMap (class: argsOf (node.${class} or {}))
          |> lib.filter (arg: lib.elem arg quirks)
          |> map (quirk: {inherit quirk kind;}))
        |> lib.concatLists)
      ++ (node
        |> lib.filterAttrs isAspect
        |> lib.attrValues
        |> lib.concatMap readersIn);
  in
    aspects
    |> lib.filterAttrs (name: value: builtins.isAttrs value && !(isStructuralKey name))
    |> lib.attrValues
    |> lib.concatMap readersIn;

  # Kinds of the quirks read by class lambdas: `{persistHost = ["host"]; ...}`.
  inferQuirkKinds = args:
    quirkReaders args
    |> lib.groupBy (reader: reader.quirk)
    |> lib.mapAttrs (_: readers: readers |> map (reader: reader.kind) |> lib.unique |> lib.naturalSort);

  # The path of an aspect value in `includes`, as in `__pathSetByScope`: den
  # keeps it in `__aspectChain` for nested aspects (their `meta.name` is
  # rewritten in a top-level aspect's `includes`), and names a top-level one
  # `den.aspects.<name>`. Null for inline includes, which den names after their
  # position (`den.aspects.ana.includes.[definition 1-entry 1]`).
  aspectPath = value: let
    name = value.meta.name or "";
  in
    if !(builtins.isAttrs value)
    then null
    else if value ? __aspectChain
    then lib.concatStringsSep "/" value.__aspectChain
    else if lib.hasInfix "[" name
    then null
    else if lib.hasPrefix "den.aspects." name
    then lib.removePrefix "den.aspects." name
    # The top level of a namespace, e.g. `den.ful.niri.entry`. Any further dot is
    # part of the aspect's own name.
    else if lib.hasPrefix "den.ful." name
    then let
      parts = name |> lib.removePrefix "den.ful." |> lib.splitString ".";
    in "${lib.head parts}/${parts |> lib.tail |> lib.concatStringsSep "."}"
    else null;

  # Shared by all hosts, so the aspects are walked once.
  inferredQuirkKinds = inferQuirkKinds {
    inherit (config.amanako) entityKinds;
    aspects = allAspects;
    quirks = allQuirks;
  };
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
    den.reservedKeys = ["entityKinds" "partOf"];

    amanako.lib = {
      inherit aspectPath inferQuirkKinds;

      # `entities` are the entities to check, each with the aspects it includes
      # itself: `{name; kind; includes = ["core/nix/nh" ...]; receives; parent;}`.
      # `receives` are its classes, and `parent` is the entity it belongs to.
      #
      # Returns lists of `{entity; kind; parent; aspect; keys; through; kinds;}`,
      # where `orphaned` has the missing aspect as `partOf` instead of `keys` and
      # `kinds`:
      # - `misplaced`: the aspect isn't meant for this kind of entity,
      # - `ignored`: the entity includes an aspect with content for its parent
      #   (`keys`), which never gets there, since the parent doesn't include it,
      # - `unreceived`: the entity receives none of the classes (`keys`) the aspect
      #   has for its kind, e.g. `hm` for a user without Home Manager,
      # - `orphaned`: the aspect is part of another one, which neither the entity
      #   nor its parent (through `provides.to-users`) includes.
      #
      # `parent` is the name of the entity's parent (null for a host), `through`
      # the entity's aspects listing the aspect in their `includes`, and `kinds`
      # the `entityKinds` that would accept the inclusion.
      checkEntityKinds = {
        entities,
        # Overridden only by tests.
        aspects ? allAspects,
        entityKinds ? config.amanako.entityKinds,
        quirks ? allQuirks,
        inferred ? inferredQuirkKinds,
        overrides ? config.amanako.quirkKinds,
      }: let
        kinds = lib.attrNames entityKinds;

        kindsOfQuirk = quirk:
          overrides.${quirk}
          or inferred.${quirk}
          or (throw "No class lambda takes the quirk `${quirk}` as an argument, so its entity kind is unknown. Remove the quirk, or set `amanako.quirkKinds.${quirk}` next to its declaration.");

        # A quirk of several kinds says nothing about who an aspect is meant for.
        quirksOf = lib.genAttrs kinds (kind: quirks |> lib.filter (quirk: kindsOfQuirk quirk == [kind]));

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

        includers = entity: path:
          entity.includes
          |> lib.filter (includer: let
            node = findAspect includer;
          in
            includer
            != path
            && node != null
            && lib.elem path (node.includes or [] |> map aspectPath));

        dotted = lib.replaceStrings ["/"] ["."];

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

        report = {
          entity,
          path,
          node,
        }: keys: {
          entity = entity.name;
          inherit (entity) kind;
          parent = entity.parent.name or null;
          inherit keys;
          aspect = dotted path;
          through = includers entity path |> map dotted;
          kinds = (node.entityKinds or (inferKinds node) ++ [entity.kind]) |> lib.unique |> lib.naturalSort;
        };

        # Reports the inclusions for which `keysOf` finds any.
        reportKeys = keysOf:
          lib.concatMap (inclusion: let
            keys = keysOf inclusion;
          in
            lib.optional (keys != []) (report inclusion keys));
      in {
        orphaned =
          inclusions
          |> lib.filter ({
            entity,
            node,
            ...
          }:
            node
            ? partOf
            && !(lib.elem (aspectPath node.partOf) (entity.includes ++ entity.parent.includes or [])))
          |> map ({
            entity,
            path,
            node,
          }: {
            entity = entity.name;
            inherit (entity) kind;
            parent = entity.parent.name or null;
            aspect = dotted path;
            through = includers entity path |> map dotted;
            partOf = dotted (aspectPath node.partOf);
          });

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
