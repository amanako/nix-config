{lib, ...}: {
  den.aspects.core.impermanence.persist-user-collector = let
    sanitize = entry:
      if builtins.isAttrs entry
      then lib.filterAttrs (_: value: value != null) entry
      else entry;

    mkPersist = data: {
      directories =
        data
        |> lib.concatMap (entries: entries.directories)
        |> map sanitize
        |> lib.unique;

      files =
        data
        |> lib.concatMap (entries: entries.files)
        |> map sanitize
        |> lib.unique;
    };
  in {
    # Handles users without Home Manager through `provides.to-hosts`.
    entityKinds = ["user"];

    hm = {
      host,
      persistUser,
      ...
    }: let
      cfg = host.settings.core.impermanence;
    in
      lib.optionalAttrs (!cfg.mountHomeDir) {
        home.persistence.${cfg.persistenceDir} = persistUser |> mkPersist;
      };

    provides.to-hosts.nixos = {
      host,
      user,
      persistUser,
      ...
    }: let
      isInHM =
        user.classes
        |> lib.elem "homeManager";
      cfg = host.settings.core.impermanence;
    in
      lib.optionalAttrs (!isInHM && !cfg.mountHomeDir) {
        environment.persistence.${cfg.persistenceDir}.users.${user.userName} = persistUser |> mkPersist;
      };
  };
}
