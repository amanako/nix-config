# Where a backup reads a path from, for `sys.restic.client`:
#
# - `amanako.lib.isWithin parents path`: whether `path` is one of `parents` or
#   below one.
# - `amanako.lib.fsTypeOf config path`: the type of the filesystem holding `path`,
#   null if none is declared.
# - `(amanako.lib.backupSource host).persisted path`: where a persisted path
#   really is: in `persistenceDir` on hosts with impermanence, except `/home` when
#   that is mounted by itself.
# - `(amanako.lib.backupSource host).frozen path`: the same path inside the
#   snapshot, on hosts including `sys.restic.client.with-btrfs-snapshots`.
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

  # Of several paths containing another, the longest holds its files.
  innermost = pathOf: candidates:
    candidates
    |> lib.sort (a: b: lib.stringLength (pathOf a) > lib.stringLength (pathOf b))
    |> lib.head;
in {
  amanako.lib = {
    isWithin = parents: path: lib.any (parent: path == parent || below parent path) parents;

    fsTypeOf = config: path: let
      holding =
        config.fileSystems
        |> lib.attrValues
        |> lib.filter (fileSystem: isWithin [fileSystem.mountPoint] path);
    in
      if holding == []
      then null
      else (innermost (fileSystem: fileSystem.mountPoint) holding).fsType;

    backupSource = host: let
      impermanent = includesAspect {inherit host;} den.aspects.core.impermanence;
      impermanence = host.settings.core.impermanence;

      subvolumes =
        lib.optionals (includesAspect {inherit host;} den.aspects.sys.restic.client.with-btrfs-snapshots)
        host.settings.sys.restic.client.with-btrfs-snapshots.subvolumes;
    in {
      inherit impermanent;

      persisted = path:
        if !impermanent || (impermanence.mountHomeDir && isWithin ["/home"] path)
        then path
        else "${toString impermanence.persistenceDir}${path}";

      # "Frozen" is the copy of a path that no longer changes: the one in the
      # read-only snapshot `with-btrfs-snapshots` takes at `<subvolume>/.backup` just
      # before a backup. Paths outside its subvolumes have none, so they stay as
      # they are: with `/persist`, `/persist/var/lib/x` becomes
      # `/persist/.backup/var/lib/x`, and `/mnt/x` stays `/mnt/x`.
      frozen = path: let
        holding = subvolumes |> lib.filter (subvolume: isWithin [subvolume] path);
        subvolume = innermost lib.id holding |> lib.removeSuffix "/";
      in
        if holding == []
        then path
        else "${subvolume}/.backup${lib.removePrefix subvolume path}";
    };
  };
}
