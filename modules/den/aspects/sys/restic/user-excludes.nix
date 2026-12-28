{
  amanako,
  lib,
  ...
}: {
  den.aspects.sys.restic.client.user-excludes = {
    description = "Leaves out of the host's backup what its users exclude with `backupExcludeUser`.";

    # The host's restic service reads the files, whether or not the user has Home
    # Manager.
    entityKinds = ["user"];

    provides.to-hosts.nixos = {
      config,
      host,
      user,
      backupExcludeUser,
      persistUser,
      ...
    }: let
      inherit (host.settings.sys.restic.client) server;
      source = amanako.lib.backupSource host;
      inherit (config.users.users.${user.userName}) home;

      excludes = backupExcludeUser |> lib.concatMap (record: record.paths);

      persisted =
        persistUser
        |> lib.concatMap (contribution:
          (contribution.directories |> map (entry: entry.directory or entry))
          ++ (contribution.files |> map (entry: entry.file or entry)));
      unknown = excludes |> lib.filter (path: !(amanako.lib.isWithin persisted path));
    in {
      assertions = [
        {
          # Otherwise the whole home directory is backed up, and `persistUser`
          # says little about what is in it.
          assertion = !source.impermanent || host.settings.core.impermanence.mountHomeDir || unknown == [];
          message = ''
            sys.restic.client: `backupExcludeUser` of ${user.userName} names paths that aren't persisted: ${lib.concatStringsSep ", " unknown}.
            Each must be in `persistUser`, or below a path that is. Look for a typo, or remove it.
          '';
        }
      ];

      services.restic.backups.${server}.exclude =
        excludes
        |> map (path: "${home}/${path}")
        |> map source.persisted
        |> map source.frozen;
    };
  };
}
