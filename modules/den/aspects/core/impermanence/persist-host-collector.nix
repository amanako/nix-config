{
  den.aspects.core.impermanence.persist-host-collector = {
    nixos = {
      persistHost,
      host,
      lib,
      ...
    }: let
      cfg = host.settings.core.impermanence;

      sanitize = entry:
        if builtins.isAttrs entry
        then lib.filterAttrs (_: value: value != null) entry
        else entry;
    in {
      environment.persistence."${cfg.persistenceDir}" = {
        directories =
          persistHost
          |> lib.concatMap (entries: entries.directories)
          |> map sanitize
          |> lib.unique;
        files =
          persistHost
          |> lib.concatMap (entries: entries.files)
          |> map sanitize
          |> lib.unique;
      };
    };
  };
}
