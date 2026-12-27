# Where a backup reads a path from, for `sys.restic.client`:
#
# - `amanako.lib.isWithin parents path`: whether `path` is one of `parents` or
#   below one.
# - `(amanako.lib.backupSource host).persisted path`: where a persisted path
#   really is: in `persistenceDir` on hosts with impermanence, except `/home` when
#   that is mounted by itself.
{
  config,
  den,
  lib,
  ...
}: let
  inherit
    (config.amanako.lib)
    includesAspect
    isWithin
    ;

  below = parent: path: lib.hasPrefix "${lib.removeSuffix "/" parent}/" path;
in {
  amanako.lib = {
    isWithin = parents: path: lib.any (parent: path == parent || below parent path) parents;

    backupSource = host: let
      impermanent = includesAspect {inherit host;} den.aspects.core.impermanence;
      impermanence = host.settings.core.impermanence;
    in {
      inherit impermanent;

      persisted = path:
        if !impermanent || (impermanence.mountHomeDir && isWithin ["/home"] path)
        then path
        else "${toString impermanence.persistenceDir}${path}";
    };
  };
}
