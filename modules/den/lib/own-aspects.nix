# What an entity includes itself, leaving out what its users include, unlike
# `host.aspects` and the registry's `hasAspect`:
#
# - `amanako.lib.ownAspects {host; entity ? host;}`: those aspects, as
#   slash-joined attrpaths ("core/nix/nh").
# - `amanako.lib.includesAspect {host; entity ? host;} aspect`: whether `aspect`
#   (a value like `den.aspects.security.sops` or `niri.entry`) is one of them. Taking the value
#   and not a path makes a renamed or moved aspect fail at the call site
#   instead of answering false.
#
# Den has no public way to ask this yet, so it reads den's internal
# `__pathSetByScope`, which the host keeps for itself and each of its users.
# Read it only through these functions.
{
  config,
  lib,
  ...
}: let
  ownPaths = {
    host,
    entity ? host,
  }:
    host.__pathSetByScope.${entity.id_hash} or {};
in {
  amanako.lib = {
    ownAspects = scope: lib.attrNames (ownPaths scope);

    includesAspect = scope: aspect: let
      path = config.amanako.lib.aspectPath aspect;
    in
      if path == null
      then throw "amanako.lib.includesAspect: expected an aspect with a path, such as `den.aspects.security.sops` or `niri.entry`, and not a group (`._`) or an inline one."
      else ownPaths scope ? ${path};
  };
}
