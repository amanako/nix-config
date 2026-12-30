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

  # Persisted: when the last backup succeeded, and a place for a password file.
  stateDir = "restic-client";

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

    provides.to-users.includes = [den.aspects.sys.restic.client.user-excludes];

    hostSettings = {
      server = mkOption {
        type = types.str;
        example = "homeserver";
        description = "Name of the host whose restic server to back up to.";
      };

      serverPasswordHash = mkOption {
        type = types.nullOr (types.strMatching "\\$2[aby]\\$[0-9]{2}\\$.{53}");
        # Checked below: `just restic-secret` reads the settings before it is set.
        default = null;
        example = "$2b$05$abcdefghijklmnopqrstuuABCDEFGHIJKLMNOPQRSTUVWXYZ01234";
        description = ''
          Bcrypt hash of the password in `serverPassword`, from which the server
          makes the account. Required; `just restic-secret` prints it. It ends up in the
          Nix store, which is fine for a long random password only.
        '';
      };

      interval = mkOption {
        type = types.ints.positive;
        default = 20;
        example = 6;
        description = ''
          Hours after a successful backup before the next one. It then starts
          as soon as the server is reachable, so the server may be a machine
          that isn't always on.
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

    persistHost.directories = [
      {
        directory = "/var/lib/${stateDir}";
        mode = "0700";
      }
    ];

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
      fromSnapshots = amanako.lib.includesAspect {inherit host;} den.aspects.sys.restic.client.with-btrfs-snapshots;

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

      onBtrfs = roots |> lib.filter (path: amanako.lib.fsTypeOf config path == "btrfs");

      unit = "restic-backups-${cfg.server}";

      # For `repositoryPasswordFile`; with sops, the password is made there.
      createPassword = pkgs.writeShellScriptBin "restic-create-password" ''
        set -euo pipefail
        PATH=${lib.makeBinPath [pkgs.coreutils]}
        file=${lib.escapeShellArg cfg.repositoryPasswordFile}

        if [[ $EUID -ne 0 ]]; then
          echo "Run this as root." >&2
          exit 1
        fi
        # Replacing it would lock the existing backup.
        if [[ -e $file ]]; then
          echo "$file already exists, leaving it alone." >&2
          exit 1
        fi

        # Files made from here on are readable by root only.
        umask 077
        mkdir -p "$(dirname "$file")"

        # Random bytes, of which `tr` keeps the letters and digits and `cut` the
        # first 48. About a quarter is kept, so 1024 bytes are plenty.
        password=$(head -c 1024 /dev/urandom | LC_ALL=C tr -dc 'a-zA-Z0-9' | cut -c1-48)
        if [[ ''${#password} -ne 48 ]]; then
          echo "Couldn't generate a password." >&2
          exit 1
        fi
        printf '%s\n' "$password" > "$file"

        echo "Wrote $file. Save this password outside your machines now,"
        echo "since the backup can't be read without it:"
        echo
        echo "  $password"
      '';
    in {
      assertions = [
        {
          assertion = cfg.server != host.name;
          message = "sys.restic.client: ${host.name} would back up to itself. Choose another host as `server`.";
        }
        {
          assertion = cfg.serverPasswordHash != null;
          message = ''
            sys.restic.client: ${host.name} has no account on ${cfg.server} yet. Run `just restic-secret ${host.name}`
            and set `settings.sys.restic.client.serverPasswordHash` to the hash it prints.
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

      warnings = lib.optional (!fromSnapshots && onBtrfs != []) ''
        sys.restic.client: ${host.name} backs up files while they are in use, which can save a database
        half-written, although it has btrfs (${lib.concatStringsSep ", " onBtrfs}). Include
        `den.aspects.sys.restic.client.with-btrfs-snapshots` instead of `sys.restic.client`.
      '';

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
          |> map source.frozen
          |> lib.concat [
            ".cache"
            ".Trash-*"
            ".local/share/Trash"
          ];
        extraBackupArgs = ["--exclude-caches"];
        timerConfig = {
          OnCalendar = "*:0/30";
          RandomizedDelaySec = "5min";
          Unit = "restic-backup-if-due.service";
        };
      };

      environment.systemPackages = lib.optional (cfg.repositoryPasswordFile != null) createPassword;

      environment.etc.${pathsFile}.text = roots |> lib.unique |> map source.frozen |> lib.concatLines;

      systemd.services = {
        # What the timer starts. Starting the backup itself skips these checks.
        restic-backup-if-due = {
          description = "Back up to ${cfg.server} if it is time and it is reachable";
          wants = ["network-online.target"];
          after = ["network-online.target"];
          path = [pkgs.coreutils pkgs.curl];
          serviceConfig.Type = "oneshot";
          script = ''
            stamp=/var/lib/${stateDir}/last-success
            if [[ -e $stamp ]]; then
              age=$(( $(date +%s) - $(stat -c %Y "$stamp") ))
              # A negative age means the clock was wrong: back up.
              if (( age >= 0 && age < ${toString (cfg.interval * 3600)} )); then
                echo "The last backup is recent enough."
                exit 0
              fi
            fi

            # Any answer will do, including "unauthorized".
            if ! curl --silent --output /dev/null --max-time 20 ${lib.escapeShellArg url}; then
              echo "${cfg.server} isn't reachable, trying again later."
              exit 0
            fi

            systemctl start --no-block ${unit}.service
          '';
        };

        ${unit} = {
          environment.RESTIC_REST_USERNAME = host.name;
          serviceConfig =
            {
              # A line of progress every 10 seconds, which restic otherwise only shows
              # in a terminal. Not in `environment`, which `restic-<server>`
              # takes over.
              Environment = ["RESTIC_PROGRESS_FPS=0.1"];
              ExecStartPost = "${lib.getExe' pkgs.coreutils "touch"} /var/lib/${stateDir}/last-success";
              StateDirectory = stateDir;
              StateDirectoryMode = "0700";
            }
            # Restic's "some files couldn't be read", which is normal while they
            # are in use, but not in a snapshot.
            // lib.optionalAttrs (!fromSnapshots) {SuccessExitStatus = [3];};
        };
      };
    };
  };
}
