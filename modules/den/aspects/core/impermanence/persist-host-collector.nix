{amanako, ...}: {
  den.aspects.core.impermanence.persist-host-collector = {
    nixos = {
      persistHost,
      host,
      ...
    }: {
      environment.persistence.${host.settings.core.impermanence.persistenceDir} = amanako.lib.mergePersistence persistHost;
    };
  };
}
