{
  amanako,
  lib,
  ...
}: let
  userSettings = amanako.lib.mkSettings {key = "userSettings";};
in {
  den.reservedKeys = userSettings.reservedKeys;
  amanako.entityKinds.user.settingsKeys = userSettings.reservedKeys;

  # Function-form schema entry: receives the entity context at evaluation
  # time (like preferences.nix), so deferred userSettings can reference user/host.
  den.schema.user = args @ {config, ...}: let
    user = args.user or config;
    host = args.host or null;

    settings = userSettings.forEntity {
      context = {inherit user host lib;};
      # A user setting may be read by an aspect the host includes, so the host's
      # aspects count too.
      included =
        lib.optionals (config ? resolved) config.aspects
        ++ lib.optionals (host != null && host ? resolved) host.aspects;
    };
  in {
    options.settings = settings.option;
  };
}
