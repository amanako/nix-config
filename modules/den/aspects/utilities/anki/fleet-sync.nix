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
  den.aspects.utilities.anki.fleet-sync = {
    description = ''
      Sync Anki with one of the fleet's own servers (`sys.anki-sync-server`)
      instead of AnkiWeb. The sync key comes from sops for users including
      `security.sops`, otherwise from a file of their own. See
      `anki-sync-server.md` there.
    '';

    includes = [
      den.aspects.utilities.anki
      den.policies.collect-anki-sync-servers
    ];

    userSettings = {
      host,
      user,
      ...
    }:
      {
        server = mkOption {
          type = types.str;
          example = "homeserver";
          description = "Name of the host whose Anki sync server to use.";
        };

        syncKeyFile = mkOption {
          type = types.nullOr (types.strMatching "/.*");
          default = null;
          example = "/home/ana/keys/anki";
          description = ''
            File holding the sync key, which you provide yourself: the SHA-1 of
            `<user>:<password>` in hexadecimal, not the password. Leave null to
            use sops, by including `security.sops`.
          '';
        };
      }
      // lib.optionalAttrs (hasSops {inherit host user;}) {
        syncKey = amanako.lib.mkSecretOption {
          sops = user.settings.security.sops;
          file = "anki-fleet-sync.yaml";
          key = "key";
          description = ''
            Sync key for the server, derived from the password.
            `just anki-sync-secret` writes both.
          '';
          note = "Unused when `syncKeyFile` is set.";
        };
      };

    ankiSyncUsers = {user, ...}: [
      {
        username = user.userName;
        inherit (user.settings.utilities.anki.fleet-sync) server;
      }
    ];

    userConflicts.assertions = [
      ({
        host,
        user,
        ...
      }: [
        {
          subject = ["utilities.anki.fleet-sync"];
          target = ["utilities.anki.web-sync"];
          assertion =
            !(amanako.lib.includesAspect {
                inherit host;
                entity = user;
              }
              den.aspects.utilities.anki.web-sync);
          message = ''
            ${user.userName} includes both `utilities.anki.web-sync` (AnkiWeb) and
            `utilities.anki.fleet-sync` (the fleet's own server). Anki syncs with
            one server, so keep only one of them.
          '';
        }
      ])
    ];

    hm = {
      host,
      user,
      config,
      ankiSyncServers,
      ...
    }: let
      cfg = user.settings.utilities.anki;
      inherit (cfg.fleet-sync) server syncKeyFile;

      names = ankiSyncServers |> map (record: record.source.host.name) |> lib.unique |> lib.concatStringsSep ", ";
      urls =
        ankiSyncServers
        |> lib.filter (record: record.source.host.name == server)
        |> map (record: record.value.url);

      fromSops = syncKeyFile == null && hasSops {inherit host user;};
    in
      {
        assertions = [
          {
            assertion = urls != [];
            message = ''
              utilities.anki.fleet-sync: `${server}`, the `server` of ${user.userName}, doesn't offer an Anki sync server.
              ${
                if ankiSyncServers == []
                then "No host does. Include `den.aspects.sys.anki-sync-server` on one, with an exposure or its `endpoint` set."
                else "These hosts do: ${names}."
              }
            '';
          }
          {
            assertion = lib.length urls <= 1;
            message = "utilities.anki.fleet-sync: `${server}` publishes several URLs for its Anki sync server (${lib.concatStringsSep ", " urls}). Keep one exposure, or set its `endpoint`.";
          }
          {
            assertion = syncKeyFile != null || fromSops;
            message = ''
              utilities.anki.fleet-sync: ${user.userName} needs a sync key. Either
              - include `den.aspects.security.sops` to keep it encrypted in this repository, or
              - set `settings.utilities.anki.fleet-sync.syncKeyFile` to a file holding it.
            '';
          }
        ];

        programs.anki.profiles.${cfg.profileName}.sync = {
          autoSync = true;
          syncMedia = true;
          username = user.userName;
          keyFile =
            if fromSops
            then config.sops.secrets.anki-fleet-sync-key.path
            else syncKeyFile;
          # Anything but one URL fails the assertions above.
          url =
            if lib.length urls == 1
            then lib.head urls
            else null;
        };
      }
      # Without `security.sops` the `sops` option doesn't exist.
      // lib.optionalAttrs fromSops {
        sops.secrets.anki-fleet-sync-key = amanako.lib.toSopsSecret cfg.fleet-sync.syncKey;
      };
  };
}
