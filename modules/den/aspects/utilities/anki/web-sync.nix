{
  amanako,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  hasSops = {
    host,
    user,
  }:
    amanako.lib.includesAspect {
      inherit host;
      entity = user;
    }
    den.aspects.security.sops;
in {
  den.aspects.utilities.anki.web-sync = {
    description = ''
      Sync Anki with AnkiWeb. The sync key comes from sops for users including
      `security.sops`, otherwise from a file of their own. See
      `key-file-setup.md` for obtaining the key.
    '';

    includes = [
      den.aspects.utilities.anki
    ];

    userSettings = {
      host,
      user,
      ...
    }:
      {
        syncKeyFile = mkOption {
          type = types.nullOr (types.strMatching "/.*");
          default = null;
          example = "/home/ana/keys/ankiweb";
          description = ''
            File holding the AnkiWeb sync key (not the password), which you
            provide yourself. Leave null to use sops, by including
            `security.sops`.
          '';
        };
      }
      // lib.optionalAttrs (hasSops {inherit host user;}) {
        syncKey = amanako.lib.mkSecretOption {
          sops = user.settings.security.sops;
          file = "anki-key.yaml";
          key = "anki-key";
          description = "AnkiWeb sync key (not the password).";
          note = "Unused when `syncKeyFile` is set.";
        };
      };

    hm = {
      host,
      user,
      config,
      ...
    }: let
      cfg = user.settings.utilities.anki;
      inherit (cfg.web-sync) syncKeyFile;

      fromSops = syncKeyFile == null && hasSops {inherit host user;};
    in
      {
        assertions = [
          {
            assertion = syncKeyFile != null || fromSops;
            message = ''
              utilities.anki.web-sync: ${user.userName} needs a sync key. Either
              - include `den.aspects.security.sops` to keep it encrypted in this repository, or
              - set `settings.utilities.anki.web-sync.syncKeyFile` to a file holding it.
            '';
          }
        ];

        programs.anki.profiles.${cfg.profileName}.sync = {
          autoSync = true;
          syncMedia = true;
          keyFile =
            if fromSops
            then config.sops.secrets.anki-key.path
            else syncKeyFile;
        };
      }
      # Without `security.sops` the `sops` option doesn't exist.
      // lib.optionalAttrs fromSops {
        sops.secrets.anki-key = amanako.lib.toSopsSecret cfg.web-sync.syncKey;
      };
  };
}
