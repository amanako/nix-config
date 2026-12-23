{
  amanako,
  lib,
  ...
}: {
  den.aspects.core.impermanence.persist-user-collector = let
    inherit (amanako.lib) mergePersistence;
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
        home.persistence.${cfg.persistenceDir} = mergePersistence persistUser;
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
        environment.persistence.${cfg.persistenceDir}.users.${user.userName} = mergePersistence persistUser;
      };
  };
}
