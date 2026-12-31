# `amanako.lib.mkSettings`: the typed `settings` namespace of an entity, built
# from what the aspects it includes declare. Called by the host and user schema
# (modules/den/schema/{host,user}/settings.nix); see docs/settings.md.
{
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

  show = lib.concatStringsSep ".";

  # Fails on settings no option exists for, as the module system does, but tells
  # when they belong to an aspect that isn't included. `path` is where the type
  # is used, below `settings`. `aspectFor` gets the path and value of such a
  # setting and returns the path of its aspect, or null.
  noOtherSettings = {
    path,
    aspectFor,
    known,
  }:
    lib.mkOptionType {
      name = "noOtherSettings";
      description = "no other settings";
      merge = loc: defs: let
        inherit (lib.head defs) value;
        name = lib.head (lib.attrNames value);
        aspect = aspectFor (path ++ [name]) value.${name};
        settings = lib.take (lib.length loc - lib.length path) loc;
      in
        throw (
          if aspect != null
          then ''
            `${show (settings ++ aspect)}` is set, but `${show aspect}` isn't included there.
            Include it, or an aspect that brings it, or remove its settings.
          ''
          else ''
            The option `${show (loc ++ [name])}` does not exist. ${
              if known == []
              then "There are no settings at `${show loc}`."
              else "Settings at `${show loc}`: ${lib.concatStringsSep ", " known}."
            }
          ''
        );
    };

  # A settings block may be:
  #   - a plain options attrset ({ foo = mkOption {...}; })
  #   - module-shaped ({ imports; config; options; })
  #   - a function receiving the entity context ({ host, ... }: <one of the above>)
  # Normalize to module-shaped. Passing `context` lets a block reference the
  # entity without the circular dependency of reading `_module.args`.
  reshapeSettings = context: raw: let
    settings =
      if builtins.isFunction raw
      then raw context
      else raw;
  in {
    imports = settings.imports or [];
    config = settings.config or {};
    options = removeAttrs settings ["imports" "config"];
  };
in {
  # Returns the `reservedKeys` den has to know, which are the same for the whole
  # flake, and `forEntity` for what depends on one host or user.
  amanako.lib.mkSettings = {
    # Reserved key aspects declare their settings under, e.g. "hostSettings".
    key,
    # Other reserved keys adding options to an aspect's settings, each with a
    # function from the entity context and the key's value to those options.
    extraKeys ? {},
    # Overridden only by tests.
    aspects ? den.aspects or {},
    namespaces ? den.ful or {},
    contentKeys ? (den.classes or {}) // (den.quirks or {}),
  }: let
    settingsKeys = [key] ++ lib.attrNames extraKeys;
    declaresSettings = node: lib.any (k: node ? ${k}) settingsKeys;

    # Inside an aspect, a class or quirk name holds content. At the root of the
    # tree and of a namespace, every name is an aspect's.
    holdsAspects = path: path == [] || (lib.length path == 1 && namespaces ? ${lib.head path});

    childAspects = path: node:
      node
      |> lib.filterAttrs (
        name: child:
          !(isStructuralKey name)
          && builtins.isAttrs child
          && (
            holdsAspects path
            || !(contentKeys ? ${name})
            # Den reads the name as a class or quirk, so this would never apply.
            || (declaresSettings child
              && throw ''
                The aspect `${show (path ++ [name])}` declares settings, but `${name}` is the name of a class or quirk,
                so it is read as content of `${show path}`. Rename the aspect.
              '')
          )
      );

    hasSettingsDeep = path: node:
      declaresSettings node
      || (childAspects path node |> lib.attrNames |> lib.any (name: hasSettingsDeep (path ++ [name]) node.${name}));

    settingsChildren = path: node:
      childAspects path node
      |> lib.filterAttrs (name: hasSettingsDeep (path ++ [name]));

    # Every aspect, included or not.
    allAspects =
      aspects
      // (namespaces
        |> lib.mapAttrs (_: lib.filterAttrs (name: _: !(isStructuralKey name)))
        |> lib.filterAttrs (_: namespace: namespace != {}));

    # The aspect the settings in `value` at `path` would be of: the deepest one
    # on the way to the first of them. Null when none declares any there.
    aspectFor = let
      find = done: node: rest: value: let
        name =
          if rest != []
          then lib.head rest
          else if builtins.isAttrs value
          then lib.findFirst (name: children ? ${name}) null (lib.attrNames value)
          else null;
        children = settingsChildren done node;
        deeper =
          if name == null || !(children ? ${name})
          then null
          else
            find (done ++ [name]) children.${name} (lib.drop 1 rest) (
              if rest != []
              then value
              else value.${name}
            );
      in
        if deeper != null
        then deeper
        else if rest == [] && declaresSettings node
        then done
        else null;
    in
      find [] allAspects;

    # `context` is passed to settings blocks that are functions. `included` are the
    # resolved aspects (`<entity>.aspects`) to keep settings of; their `identity`
    # is the slash-joined attrpath, e.g. "core/displayManagers/ly".
    forEntity = {
      context,
      included,
    }: let
      # The submodule of one aspect: its own settings, and a child for each
      # sub-aspect with settings.
      nodeModule = path: node: let
        own = reshapeSettings context (node.${key} or {});
        children = settingsChildren path node;
        shadowed = lib.attrNames (builtins.intersectAttrs children own.options);
      in {
        config = lib.mkMerge [
          own.config
          {
            _module.freeformType = noOtherSettings {
              inherit path aspectFor;
              known = lib.naturalSort (lib.unique (lib.attrNames own.options ++ lib.attrNames children));
            };
          }
        ];

        # Imported, so that one clashing with a setting of its own fails instead
        # of being replaced.
        imports =
          own.imports
          ++ (extraKeys
            |> lib.filterAttrs (k: _: node ? ${k})
            |> lib.mapAttrsToList (k: toOptions: {options = toOptions context node.${k};}));

        # The check is here rather than around the module: the type is built while
        # the aspects are still being evaluated.
        options =
          lib.throwIf (shadowed != []) ''
            `${show path}` declares the ${key} `${lib.concatStringsSep "`, `" shadowed}`, but also has a sub-aspect of the same name with its own settings.
            Both would be `settings.${show (path ++ [(lib.head shadowed)])}`. Rename one of them.
          '' (own.options
            // (children
              |> lib.mapAttrs (
                name: child:
                  mkOption {
                    type = types.submodule (nodeModule (path ++ [name]) child);
                    default = {};
                    description = "Settings under ${name}.";
                  }
              )));
      };

      # What the other side sends (`<aspect>/to-hosts`) can have settings of its
      # own, and uses those of `<aspect>`.
      includedSet =
        included
        |> lib.concatMap (node: let
          path = node.identity or "";
        in [path (path |> lib.removeSuffix "/to-hosts" |> lib.removeSuffix "/to-users")])
        |> (paths: lib.genAttrs paths (_: true));

      # Keep only the aspects the entity includes, so that a setting of any other
      # aspect is an unknown option. Those on the way to an included one only
      # lead there, without settings of their own.
      prune = path: node: let
        children = childAspects path node;
        kept =
          children
          |> lib.filterAttrs (_: child: child._type or null != "option")
          |> lib.mapAttrs (name: prune (path ++ [name]))
          |> lib.filterAttrs (_: child: child != null);
        others = removeAttrs node (lib.attrNames children);
      in
        if includedSet ? ${lib.concatStringsSep "/" path}
        then others // kept
        else if kept != {}
        then removeAttrs others settingsKeys // kept
        else null;

      tree = let
        pruned = prune [] allAspects;
      in
        if pruned == null
        then {}
        else pruned;

      declarationsIn = k: path: node:
        lib.optional (node ? ${k}) {
          aspect = path;
          value = node.${k};
        }
        ++ (settingsChildren path node
          |> lib.mapAttrsToList (name: declarationsIn k (path ++ [name]))
          |> lib.concatLists);
    in {
      # The `settings` option of the entity.
      option =
        mkOption {
          type = types.submodule (nodeModule [] tree);
          default = {};
          description = "Settings of the included aspects, at each aspect's attrpath.";
        }
        // {
          identity = false;
        };

      # Every included aspect's value of a reserved key, as `{aspect; value;}` with
      # the aspect's attrpath, which is also where its settings are.
      declarationsOf = k: declarationsIn k [] tree;
    };
  in {
    inherit forEntity;
    reservedKeys = settingsKeys;
  };
}
