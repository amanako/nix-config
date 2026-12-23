{amanako, ...}: {
  den.aspects.core.impermanence.persist-host-collector = {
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
