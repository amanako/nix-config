{
  amanako,
  den,
  ...
}: {
  den.aspects.core.impermanence.persist-host-collector = {
    partOf = den.aspects.core.impermanence;

    nixos = {
      persistHost,
      host,
      ...
    }: let
      merged = amanako.lib.mergePersistence "persistHost" persistHost;
    in {
      environment.persistence.${host.settings.core.impermanence.persistenceDir} = {
        inherit (merged) directories files;
      };

      inherit (merged) assertions;
    };
  };
}
