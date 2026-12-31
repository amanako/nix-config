# `amanako.lib.redundantIncludes`: finds what an entity or aspect includes although
# another aspect it includes brings it already, and shows so by its path. Called by
# `basic.redundant-includes-checker` for every host and its users, and by the check
# `aspect-coverage` for all other aspects.
#
# - Parent: `masm` next to `masm.with-debugger`.
# - Namespace entry: `nixvim.entry` next to any other aspect of `nixvim`.
# - Member of a group: `dev.tools.git` next to `dev.tools._`.
# - The same aspect twice.
#
# Whatever else comes along isn't reported, as the path doesn't tell:
# `sys.prometheus` next to `sys.tailscale-exposure.grafana`.
#
# Neither is what only comes along under a condition (`den.lib.policy.when`), or
# what an `excludes` on the way keeps out.
{
  config,
  den,
  lib,
  ...
}: let
  inherit (config.amanako.lib) aspectPath;

  dotted = lib.replaceStrings ["/"] ["."];

  # What den's namespaces have next to their aspects.
  isNamespaceKey = name: lib.elem name ["stages" "schema" "classes" "_module" "_"];

  # The paths of an entity's own aspect. Den combines several (`ana` with
  # `ana@box`) in one without a path, which includes them.
  rootsOf = aspect: let
    path = aspectPath aspect;
  in
    if path != null
    then [path]
    else aspect.includes or [] |> lib.concatMap rootsOf;
in {
  # `redundantIncludes` for a host or user, given the aspects it includes itself.
  amanako.lib.redundantIncludesOf = entity: included:
    config.amanako.lib.redundantIncludes {
      roots = rootsOf entity.aspect;
      inherit included;
      entry = {
        includes = entity.includes or [];
        excludes = entity.excludes or [];
      };
    };

  amanako.lib.redundantIncludes = {
    # Paths of the entity's own aspects, e.g. ["ana"], or of any other aspect.
    roots,
    # Every aspect the entity includes itself, as from `amanako.lib.ownAspects`:
    # what those below its own aspects list counts too. Empty for other aspects.
    included ? [],
    # `includes` and `excludes` of the entity's entry, next to its settings.
    entry ? {},
    # Overridden only by tests.
    aspects ? den.aspects // den.ful,
    namespaces ? den.ful,
  }: let
    # What one value in `includes` stands for, as `{path; name; members;}`: `path`
    # is null for a group (`._`), which has `members` instead. Nothing for other
    # content, and what an inline aspect lists counts as listed next to it.
    entriesOf = value: let
      path = aspectPath value;
      members = pathsOf value.includes;
      # Den makes the group of an aspect only when it is called, and only then
      # does it have a name.
      called = value {};
      isAspectGroup =
        value
        ? __functor
        && !(value ? meta)
        && lib.functionArgs (value.__functor value) == {}
        && lib.hasSuffix "._" (called.name or "");
      # That of a namespace is an inline aspect with everything in it.
      namespace = lib.head (lib.splitString "/" (lib.head members));
      isNamespaceGroup =
        members
        != []
        && namespaces ? ${namespace}
        && members == (namespaces.${namespace} |> lib.attrNames |> lib.filter (name: !(isNamespaceKey name)) |> map (name: "${namespace}/${name}"));
    in
      if path != null
      then [
        {
          inherit path;
          name = dotted path;
          members = [];
        }
      ]
      else if !(builtins.isAttrs value)
      then []
      else if isAspectGroup
      then [
        {
          path = null;
          inherit (called) name;
          members = pathsOf called.includes;
        }
      ]
      else if !(value ? includes)
      then []
      else if isNamespaceGroup
      then [
        {
          path = null;
          name = "${namespace}._";
          inherit members;
        }
      ]
      else lib.concatMap entriesOf value.includes;

    pathsOf = includes:
      includes
      |> lib.concatMap entriesOf
      |> lib.concatMap (entry: lib.optional (entry.path != null) entry.path ++ entry.members);

    aspectAt = path: lib.attrByPath (lib.splitString "/" path) {} aspects;
    includesOf = path: (aspectAt path).includes or [];
    excludesOf = path: (aspectAt path).excludes or [] |> pathsOf;

    # The entity's own aspects and those below them, e.g. `ana.hardware`.
    own =
      included
      |> lib.filter (path: roots |> lib.any (root: lib.hasPrefix "${root}/" path))
      |> (below: lib.unique (roots ++ below));

    listed =
      own
      |> lib.concatMap includesOf
      |> (includes: entry.includes or [] ++ includes)
      |> lib.concatMap entriesOf;

    # Whether the path of `other` shows that `path` comes along with it.
    shows = path: other: let
      namespace = lib.removeSuffix "/entry" path;
    in
      lib.hasPrefix "${path}/" other
      || (namespace != path && !(lib.hasInfix "/" namespace) && lib.hasPrefix "${namespace}/" other);

    ownExcludes = pathsOf (entry.excludes or []) ++ lib.concatMap excludesOf own;

    # Excluding an aspect excludes those below it.
    isExcluded = excludes: path: excludes |> lib.any (excluded: path == excluded || lib.hasPrefix "${excluded}/" path);

    # Whether including `other` brings `path`, directly or through others. An
    # aspect's `excludes` hold for everything below it.
    brings = path: other: let
      search = excludes: seen: from: let
        excludes' = excludes ++ excludesOf from;
        seen' = seen ++ [from];
      in
        pathsOf (includesOf from)
        |> lib.filter (next: !(lib.elem next seen') && !(isExcluded excludes' next))
        |> lib.any (next: next == path || search excludes' seen' next);
    in
      !(isExcluded ownExcludes other) && search ownExcludes [] other;

    bringsAndShows = path: entry:
      entry.path
      != path
      && ((lib.elem path entry.members && !(isExcluded ownExcludes path))
        || (lib.optional (entry.path != null) entry.path
          ++ entry.members
          |> lib.filter (shows path)
          |> lib.any (brings path)));

    isGroup = entry: entry.path == null;
  in
    # `{aspect; count; through;}` for each include to remove: how often it is
    # listed, and the names of the includes bringing it.
    listed
    |> lib.filter (entry: !(isGroup entry))
    |> map (entry: entry.path)
    |> lib.unique
    |> map (path: {
      aspect = dotted path;
      count = listed |> lib.count (entry: entry.path == path);
      through =
        listed
        |> lib.filter (bringsAndShows path)
        |> map (entry: entry.name)
        |> lib.unique;
    })
    |> lib.filter ({
      count,
      through,
      ...
    }:
      count > 1 || through != []);
}
