{
  amanako,
  den,
  lib,
  ...
}: {
  den.aspects.core.impermanence.persist-user-collector = let
    # Where impermanence takes the entries, and the conflicts between them.
    persist = persistUser: let
      merged = amanako.lib.mergePersistence "persistUser" persistUser;
    in {
      entries = {inherit (merged) directories files;};
      inherit (merged) assertions;
    };
  in {
    # Handles users without Home Manager through `provides.to-hosts`.
    entityKinds = ["user"];
    partOf = den.aspects.core.impermanence;

    hm = {
      host,
      persistUser,
      ...
    }: let
      cfg = host.settings.core.impermanence;
      merged = persist persistUser;
    in
      lib.optionalAttrs (!cfg.mountHomeDir) {
        home.persistence.${cfg.persistenceDir} = merged.entries;
        inherit (merged) assertions;
      };

    provides.to-hosts.nixos = {
      host,
      user,
      persistUser,
      ...
    }: let
      isInHM = lib.elem "homeManager" user.classes;
      cfg = host.settings.core.impermanence;
      merged = persist persistUser;
    in
      lib.optionalAttrs (!isInHM && !cfg.mountHomeDir) {
        environment.persistence.${cfg.persistenceDir}.users.${user.userName} = merged.entries;
        inherit (merged) assertions;
      };
  };
}
