# `amanako.lib.ownAspects {host; entity ? host;}`: the aspects an entity includes
# itself, as slash-joined attrpaths ("core/nix/nh"). For a host that leaves out
# what its users include, unlike `host.aspects` and the registry's `hasAspect`.
#
# Den has no public way to ask this yet, so it reads den's internal
# `__pathSetByScope`, which the host keeps for itself and each of its users.
# Read it only through this function.
{lib, ...}: {
  amanako.lib.ownAspects = {
    host,
    entity ? host,
  }:
    lib.attrNames (host.__pathSetByScope.${entity.id_hash} or {});
}
