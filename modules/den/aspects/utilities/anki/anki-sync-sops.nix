{
  amanako,
  den,
  ...
}: {
  den.aspects.utilities.anki.sync-sops = {
    description = ''
      Sync Anki with AnkiWeb using a sops-encrypted sync key. See
      `key-file-setup.md` for obtaining the key.
    '';

    includes = [
      den.aspects.utilities.anki
      den.aspects.security.sops-user
    ];

    userSettings = {user, ...}: {
      syncKey = amanako.lib.mkSecretOption {
        sops = user.settings.security.sops-user;
        file = "anki-key.yaml";
        key = "anki-key";
        description = "AnkiWeb sync key.";
      };
    };

    hm = {
      user,
      config,
      ...
    }: let
      cfg = user.settings.utilities.anki;
    in {
      sops.secrets.anki-key = amanako.lib.toSopsSecret cfg.sync-sops.syncKey;

      programs.anki.profiles.${cfg.profileName}.sync = {
        autoSync = true;
        syncMedia = true;
        keyFile = config.sops.secrets.anki-key.path;
      };
    };
  };
}
