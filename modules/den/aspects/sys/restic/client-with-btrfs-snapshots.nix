{
  amanako,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.sys.restic.client.with-btrfs-snapshots = {
    description = ''
      Back up from read-only btrfs snapshots, taken just before and deleted
      afterwards, so files don't change while they are read. Databases are saved
      as if the power had gone out, which they are built to recover from.
    '';

    includes = [den.aspects.sys.restic.client];

    hostSettings = {host, ...}: {
      subvolumes = mkOption {
        type = types.listOf (types.strMatching "/.*");
        default = let
          inherit (host.settings.core) impermanence;
        in
          lib.optionals (amanako.lib.includesAspect {inherit host;} den.aspects.core.impermanence)
          ([(toString impermanence.persistenceDir)] ++ lib.optional impermanence.mountHomeDir "/home");
        defaultText = "`persistenceDir`, and `/home` with `mountHomeDir`, on hosts with impermanence";
        example = ["/home"];
        description = ''
          Mount points of the btrfs subvolumes to snapshot. Paths outside them
          are backed up as they are. Snapshots leave out subvolumes nested in
          them, so list those too if they hold anything to keep.
        '';
      };
    };

    nixos = {
      config,
      host,
      pkgs,
      ...
    }: let
      inherit (host.settings.sys.restic) client;
      inherit (client.with-btrfs-snapshots) subvolumes;

      btrfs = lib.getExe' pkgs.btrfs-progs "btrfs";
      snapshotOf = subvolume: "${lib.removeSuffix "/" subvolume}/.backup";

      # "auto" is only known once mounted.
      others = subvolumes |> lib.filter (path: !(lib.elem (amanako.lib.fsTypeOf config path) ["btrfs" "auto"]));

      # Also what an interrupted backup left behind.
      delete =
        subvolumes
        |> map snapshotOf
        |> map lib.escapeShellArg
        |> lib.concatMapStrings (snapshot: ''
          if [[ -e ${snapshot} ]]; then
            ${btrfs} subvolume delete ${snapshot}
          fi
        '');

      create =
        subvolumes
        |> map (subvolume: lib.escapeShellArgs [subvolume (snapshotOf subvolume)])
        |> lib.concatMapStrings (arguments: ''
          ${btrfs} subvolume snapshot -r ${arguments}
        '');
    in {
      assertions = [
        {
          assertion = subvolumes != [];
          message = ''
            sys.restic.client.with-btrfs-snapshots: ${host.name} doesn't use impermanence, so it isn't known what to snapshot.
            Set `settings.sys.restic.client.with-btrfs-snapshots.subvolumes`, or include only `sys.restic.client`.
          '';
        }
        {
          assertion = others == [];
          message = ''
            sys.restic.client.with-btrfs-snapshots: only btrfs can be snapshotted, and on ${host.name} these aren't on it: ${lib.concatStringsSep ", " others}.
            Remove them from `subvolumes`, or include only `sys.restic.client`.
          '';
        }
      ];

      services.restic.backups.${client.server} = {
        backupPrepareCommand = ''
          #!${pkgs.runtimeShell}
          set -euo pipefail
          ${delete}
          ${create}
        '';
        backupCleanupCommand = ''
          #!${pkgs.runtimeShell}
          ${delete}
        '';
      };
    };
  };
}
