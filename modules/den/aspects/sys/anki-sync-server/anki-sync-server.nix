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

  # The service's system user and group.
  account = "anki-sync-server";
in {
  den.aspects.sys.anki-sync-server = {
    description = ''
      Anki's own sync server, used instead of AnkiWeb by the users in the
      fleet choosing it with `utilities.anki.fleet-sync`. Make it reachable with
      an exposure, or yourself and set `endpoint`. See `anki-sync-server.md`.
    '';

    includes = [den.policies.collect-anki-sync-users];

    persistHost = {host, ...}: {
      directories = [
        {
          directory = host.settings.sys.anki-sync-server.dataDir;
          user = account;
          group = account;
          mode = "0700";
        }
      ];
    };

    hostSettings = {host, ...}:
      amanako.lib.listenOptions {
        name = "the Anki sync server";
        port = 27701;
      }
      // {
        dataDir = mkOption {
          type = types.strMatching "/.+";
          default = "/var/lib/anki-sync-server";
          example = "/srv/anki";
          description = ''
            Directory of the users' collections and media, one subdirectory
            each. Persisted on impermanent hosts.
          '';
        };

        endpoint = mkOption {
          type = types.nullOr (types.strMatching "https?://.+/");
          default = null;
          example = "https://anki.example.org/";
          description = ''
            URL, ending with a slash, at which users reach the server. Leave
            unset when an exposure publishes its own. Without either, the
            server isn't offered to users.
          '';
        };

        passwordFiles = mkOption {
          type = types.attrsOf (types.strMatching "/.*");
          default = {};
          example = {ana = "/var/lib/secrets/anki-ana";};
          description = ''
            Files on the host holding users' passwords in plain text, for hosts
            without `security.sops`, or to override it for some users.
          '';
        };
      }
      // lib.optionalAttrs (amanako.lib.includesAspect {inherit host;} den.aspects.security.sops) {
        passwordsDir = mkOption {
          type = types.path;
          default = host.settings.security.sops.secretsDir + "/anki-sync";
          defaultText = "`anki-sync` in `security.sops.secretsDir`";
          description = ''
            Directory of the users' encrypted passwords: `<user>.yaml` with the
            key `password`. `just anki-sync-secret` writes them.
          '';
        };
      };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.anki-sync-server;
        owner = "sys.anki-sync-server";
        name = "the Anki sync server";
      })
    ];

    ankiSyncServers = {host, ...}: let
      inherit (host.settings.sys.anki-sync-server) endpoint;
    in
      lib.optional (endpoint != null) {url = endpoint;};

    nixos = {
      host,
      config,
      ankiSyncUsers,
      ...
    }: let
      cfg = host.settings.sys.anki-sync-server;
      listener = amanako.lib.listenerOf cfg;
      hasSops = amanako.lib.includesAspect {inherit host;} den.aspects.security.sops;

      # A user on several hosts has one account.
      usernames =
        ankiSyncUsers
        |> lib.filter (user: user.server == host.name)
        |> map (user: user.username)
        |> lib.unique
        |> lib.naturalSort;
      fromSops = lib.optionals hasSops (lib.subtractLists (lib.attrNames cfg.passwordFiles) usernames);
      without = lib.subtractLists (fromSops ++ lib.attrNames cfg.passwordFiles) usernames;

      secretName = username: "anki-sync-${username}";
    in
      {
        assertions = [
          {
            assertion = usernames != [];
            message = ''
              sys.anki-sync-server: no user syncs with the server on ${host.name}, and it doesn't start without one.
              Include `den.aspects.utilities.anki.fleet-sync` on a user with `server = "${host.name}"`, or remove the server.
            '';
          }
          {
            assertion = without == [];
            message = ''
              sys.anki-sync-server: ${host.name} has no password for: ${lib.concatStringsSep ", " without}. Either
              - include `den.aspects.security.sops` to keep them encrypted in this repository, or
              - set `settings.sys.anki-sync-server.passwordFiles.<user>` to a file on the host holding it.
            '';
          }
        ];

        networking.firewall = amanako.lib.listenFirewall listener;

        services.anki-sync-server = {
          enable = true;
          inherit (listener) address port;
          baseDirectory = cfg.dataDir;
          users =
            usernames
            |> map (username: {
              inherit username;
              passwordFile =
                cfg.passwordFiles.${
                  username
                }
                or (
                  if hasSops
                  then config.sops.secrets.${secretName username}.path
                  # Never built: lets evaluation reach the assertion above.
                  else "/missing-secret/${secretName username}"
                );
            });
        };

        # The module's dynamic user keeps its data below /var/lib/private, which
        # impermanence can't mount with the permissions systemd wants there.
        users.users.${account} = {
          isSystemUser = true;
          group = account;
        };
        users.groups.${account} = {};

        systemd = {
          tmpfiles.settings.anki-sync-server.${cfg.dataDir}.d = {
            user = account;
            group = account;
            mode = "0700";
          };

          services.anki-sync-server = {
            unitConfig.RequiresMountsFor = [cfg.dataDir];
            serviceConfig = {
              DynamicUser = lib.mkForce false;
              User = account;
              Group = account;
              UMask = "0077";
              # Always below /var/lib, whatever `dataDir` is.
              StateDirectory = lib.mkForce [];
              ReadWritePaths = [cfg.dataDir];
              # What `DynamicUser` implied.
              NoNewPrivileges = true;
              PrivateTmp = true;
              ProtectHome = "read-only";
              ProtectSystem = "strict";
              RemoveIPC = true;
              RestrictSUIDSGID = true;
            };
          };
        };
      }
      # Without `security.sops` the `sops` option doesn't exist.
      // lib.optionalAttrs hasSops {
        sops.secrets =
          fromSops
          |> map (username:
            lib.nameValuePair (secretName username) {
              sopsFile = cfg.passwordsDir + "/${username}.yaml";
              key = "password";
              description = "Password `${username}` syncs Anki with.";
              restartUnits = ["anki-sync-server.service"];
            })
          |> lib.listToAttrs;
      };
  };
}
