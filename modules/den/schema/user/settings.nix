{
  amanako,
  lib,
  ...
}: let
  userSettings = amanako.lib.mkSettings {key = "userSettings";};
in {
  den.reservedKeys = userSettings.reservedKeys;
  amanako.entityKinds.user.settingsKeys = userSettings.reservedKeys;

  # A module of the user entity: den passes it no context, so the user is
  # `config` and its host `config.host`. Settings blocks that are functions get
  # both.
  den.schema.user = {config, ...}: let
    user = config;
    inherit (config) host;

    settings = userSettings.forEntity {
      context = {inherit user host lib;};
      # Only what the user includes itself, and what its host sends it with
      # `provides.to-users`: an aspect the host includes doesn't give its users
      # its settings. `user.aspects` leaves out what the host sends.
      included =
        lib.optionals (config ? resolved)
        (amanako.lib.ownAspects {
            inherit host;
            entity = user;
          }
          |> map (identity: {inherit identity;}));
    };
  in {
    options.settings = settings.option;
  };
}
