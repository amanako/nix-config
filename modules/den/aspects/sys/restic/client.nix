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

  # In /etc. What is backed up, to look at on the host too.
  pathsFile = "restic-client/paths";
in {
  den.aspects.sys.restic.client = {
    description = ''
      Back this host up to the restic server (`sys.restic.server`) of another
      one: everything aspects persist, and the users' home directories, minus
      what they exclude. Works with or without impermanence. See `restic.md`.
    '';

    includes = [
      den.policies.backup-persisted-paths
      den.policies.collect-restic-servers
    ];

    hostSettings = {
      server = mkOption {
        type = types.str;
        example = "homeserver";
        description = "Name of the host whose restic server to back up to.";
      };

      serverPasswordHash = mkOption {
        type = types.nullOr (types.strMatching "\\$2[aby]\\$[0-9]{2}\\$.{53}");
        # Checked below, so the other settings can be read before it is set.
        default = null;
        example = "$2b$05$abcdefghijklmnopqrstuuABCDEFGHIJKLMNOPQRSTUVWXYZ01234";
        description = ''
          Bcrypt hash of the password in `serverPassword`, from which the server
          makes the account. Required. It ends up in the Nix store, which is fine
          for a long random password only.
        '';
      };
    };

    hostSecrets = {
      repositoryPassword = {
        name = "restic-repository-password";
        file = "restic.yaml";
        key = "repository-password";
        description = "Password encrypting the backup. Without it the backup can't be read, so keep a copy outside the fleet.";
        nixos = {
          path,
          host,
        }: {
          services.restic.backups.${host.settings.sys.restic.client.server}.passwordFile = path;
        };
      };

      serverPassword = {
        name = "restic-server-password";
        file = "restic.yaml";
        key = "server-password";
        description = "Password for the server, as the line `RESTIC_REST_PASSWORD=<password>`.";
        nixos = {
          path,
          host,
        }: {
          services.restic.backups.${host.settings.sys.restic.client.server}.environmentFile = path;
        };
      };
    };

    resticClients = {host, ...}: let
      cfg = host.settings.sys.restic.client;
    in {
      inherit (cfg) server;
      passwordHash = cfg.serverPasswordHash;
    };

    nixos = {
      config,
      host,
      pkgs,
      backupPaths,
      backupExcludeHost,
      resticServers,
      ...
    }: let
      cfg = host.settings.sys.restic.client;
      source = amanako.lib.backupSource host;

      names = resticServers |> map (record: record.source.host.name) |> lib.unique |> lib.concatStringsSep ", ";
      urls =
        resticServers
        |> lib.filter (record: record.source.host.name == cfg.server)
        |> map (record: record.value.url);
      # Anything but one URL fails the assertions below.
      url =
        if urls == []
        then "http://missing/"
        else lib.head urls;

      pathsOf = lib.concatMap (record: record.paths);
      declared = pathsOf backupPaths;
      # Not in `persistenceDir`, so read from where they are.
      direct = backupPaths |> lib.filter (record: !record.persisted) |> pathsOf;

      homes = host.users |> lib.attrValues |> map (user: config.users.users.${user.userName}.home);

      inherit (host.settings.core) impermanence;
      roots =
        if source.impermanent
        then
          # All of it, so nothing persisted in another way is missed.
          [(toString impermanence.persistenceDir)] ++ lib.optional impermanence.mountHomeDir "/home" ++ direct
        else declared ++ homes;

      excludes = pathsOf backupExcludeHost;
      sourceOf = path:
        if amanako.lib.isWithin direct path
        then path
        else source.persisted path;

      unknown = excludes |> lib.filter (path: !(amanako.lib.isWithin declared path));

      unit = "restic-backups-${cfg.server}";
    in {
      assertions = [
        {
          assertion = cfg.server != host.name;
          message = "sys.restic.client: ${host.name} would back up to itself. Choose another host as `server`.";
        }
        {
          assertion = cfg.serverPasswordHash != null;
          message = ''
            sys.restic.client: ${host.name} has no account on ${cfg.server} yet. Set
            `settings.sys.restic.client.serverPasswordHash` to the bcrypt hash of its password.
          '';
        }
        {
          assertion = urls != [];
          message = ''
            sys.restic.client: `${cfg.server}`, the `server` of ${host.name}, doesn't offer a restic server.
            ${
              if resticServers == []
              then "No host does. Include `den.aspects.sys.restic.server` on one, with an exposure or its `endpoint` set."
              else "These hosts do: ${names}."
            }
          '';
        }
        {
          assertion = lib.length urls <= 1;
          message = "sys.restic.client: `${cfg.server}` publishes several URLs for its restic server (${lib.concatStringsSep ", " urls}). Keep one exposure, or set its `endpoint`.";
        }
        {
          # Without impermanence anything may be excluded, as home directories are
          # backed up whole.
          assertion = !source.impermanent || unknown == [];
          message = ''
            sys.restic.client: `backupExcludeHost` on ${host.name} names paths that aren't persisted: ${lib.concatStringsSep ", " unknown}.
            Each must be in `persistHost`, or below a path that is. Look for a typo, or remove it.
          '';
        }
      ];

      services.restic.backups.${cfg.server} = {
        # Accounts only reach repositories below their own name.
        repository = "rest:${url}${host.name}/";
        initialize = true;
        # Not `paths`: the module looks at it to decide what the unit has, while
        # aspects may read systemd units to declare theirs. A path may not
        # exist yet, such as that of a service never started.
        dynamicFilesFrom = ''
          #!${pkgs.runtimeShell}
          while IFS= read -r path; do
            if [[ -e $path ]]; then
              printf '%s\n' "$path"
            else
              echo "$path doesn't exist, leaving it out." >&2
            fi
          done < /etc/${pathsFile}
        '';
        exclude =
          excludes
          |> map sourceOf
          # Previous roots, which hold only what wasn't persisted.
          |> lib.concat (lib.optional source.impermanent "${toString impermanence.persistenceDir}/old_roots")
          |> lib.concat [
            ".cache"
            ".Trash-*"
            ".local/share/Trash"
          ];
        extraBackupArgs = ["--exclude-caches"];
        timerConfig = {
          OnCalendar = "daily";
          RandomizedDelaySec = "5min";
        };
      };

      environment.etc.${pathsFile}.text = roots |> lib.unique |> lib.concatLines;

      systemd.services = {
        ${unit} = {
          environment.RESTIC_REST_USERNAME = host.name;
          serviceConfig = {
            # A line of progress every 10 seconds, which restic otherwise only shows
            # in a terminal. Not in `environment`, which `restic-<server>`
            # takes over.
            Environment = ["RESTIC_PROGRESS_FPS=0.1"];
            # Restic's "some files couldn't be read", which is normal while they
            # are in use.
            SuccessExitStatus = [3];
          };
        };
      };
    };
  };
}
