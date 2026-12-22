# What an entity includes itself, leaving out what its users include, unlike
# `host.aspects` and the registry's `hasAspect`:
#
# - `amanako.lib.ownAspects {host; entity ? host;}`: those aspects, as
#   slash-joined attrpaths ("core/nix/nh").
# - `amanako.lib.includesAspect {host; entity ? host;} aspect`: whether `aspect`
#   (a value like `den.aspects.security.sops`) is one of them. Taking the value
#   and not a path makes a renamed or moved aspect fail at the call site
#   instead of answering false.
#
# Den has no public way to ask this yet, so it reads den's internal
# `__pathSetByScope`, which the host keeps for itself and each of its users.
# Read it only through these functions.
{lib, ...}: let
  ownPaths = {
    host,
    entity ? host,
  }:
    host.__pathSetByScope.${entity.id_hash} or {};
in {
  amanako.lib = {
    ownAspects = scope: lib.attrNames (ownPaths scope);

    # A nested aspect is named after its attribute, below `aspect-chain`; a
    # top-level one `den.aspects.<name>`, with an empty chain. A namespace aspect
    # is named `den.ful.<namespace>.<path>`, with another path in
    # `__pathSetByScope`, so it isn't supported yet.
    includesAspect = scope: aspect: let
      inherit (aspect.meta) name;
      topLevel = lib.removePrefix "den.aspects." name;
      path =
        if topLevel != name
        then topLevel
        else lib.concatStringsSep "/" (aspect.meta.aspect-chain ++ [name]);
    in
      if lib.hasInfix "." path
      then throw "amanako.lib.includesAspect: aspects named like ${name} (namespace aspects) aren't supported yet."
      else ownPaths scope ? ${path};
  };
}
