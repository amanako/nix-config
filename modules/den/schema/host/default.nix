{
  den,
  inputs,
  lib,
  ...
}: {
  # A user's plain `nixos` stays with the user; `provides.to-hosts` is what
  # reaches the host. Den drops this option together with the old default in a
  # release planned for 2027-01-01; remove it then.
  den.migrations.user-host-content.acknowledged = true;

  den.schema.host = {host, ...}: {
    includes = [
      den.batteries.hostname
      den.batteries.mutual-provider
      den.aspects.basic.machine
      den.aspects.basic.time
      den.aspects.basic.home-backup
      den.aspects.basic.remove-login-timeout
      den.aspects.basic.conflicts-collector
      den.aspects.basic.ports-collector
      den.aspects.basic.entity-kinds-checker
      den.aspects.basic.redundant-includes-checker
      den.aspects.basic.channel-collector
      den.aspects.security.host-secrets-collector
      den.aspects.basic.no-primary-user-lockout
      den.aspects.basic.nscd-start-limit
    ];

    imports = {
      instantiate = inputs.${host.defaultChannel}.lib.nixosSystem;
      home-manager.module =
        inputs.${lib.replaceStrings ["nixpkgs"] ["home-manager"] host.defaultChannel}.nixosModules.home-manager;
    };
  };
}
