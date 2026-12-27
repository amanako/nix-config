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

  # Holds the report for `sys.restic.server.notify`.
  runtimeDir = "restic-server-age";
in {
  den.aspects.sys.restic.server = {
    description = ''
      Restic's REST server, keeping the backups of the hosts choosing it with
      `sys.restic.client`. They can add backups but not change or delete them.
      Make it reachable with an exposure, or yourself and set `endpoint`. See
      `restic.md`.
    '';

    includes = [den.policies.collect-restic-clients];

    provides.to-users.includes = [den.aspects.sys.restic.server.notify];

    hostSettings =
      amanako.lib.listenOptions {
        name = "the restic server";
        port = 8200;
      }
      // {
        dataDir = mkOption {
          type = types.strMatching "/.+";
          default = "/var/lib/restic";
          example = "/mnt/ssd/restic";
          description = ''
            Directory of the backups, one subdirectory per host. Persisted on
            impermanent hosts.
          '';
        };

        endpoint = mkOption {
          type = types.nullOr (types.strMatching "https?://.+/");
          default = null;
          example = "https://backup.example.org/";
          description = ''
            URL, ending with a slash, at which other hosts reach the server.
            Leave unset when an exposure publishes its own. Without either, the
            server isn't offered to other hosts.
          '';
        };

        maxAge = mkOption {
          type = types.ints.positive;
          default = 3;
          example = 7;
          description = "Days without a backup from a host after which users of this one are notified.";
        };
      };

    persistHost = {host, ...}: {
      directories = [
        {
          directory = host.settings.sys.restic.server.dataDir;
          user = "restic";
          group = "restic";
          mode = "0700";
        }
      ];
    };

    # Other hosts' backups don't belong in this host's own.
    backupExcludeHost = {host, ...}: {
      paths = [host.settings.sys.restic.server.dataDir];
    };

    ports = {host, ...}: [
      (amanako.lib.listenClaim {
        listener = amanako.lib.listenerOf host.settings.sys.restic.server;
        owner = "sys.restic.server";
        name = "the restic server";
      })
    ];

    resticServers = {host, ...}: let
      inherit (host.settings.sys.restic.server) endpoint;
    in
      lib.optional (endpoint != null) {url = endpoint;};

    nixos = {
      host,
      pkgs,
      resticClients,
      ...
    }: let
      cfg = host.settings.sys.restic.server;
      listener = amanako.lib.listenerOf cfg;

      choosing =
        resticClients
        |> lib.filter (record: record.value.server == host.name)
        |> map (record: {
          inherit (record.source.host) name;
          inherit (record.value) passwordHash;
        })
        |> lib.sort (a: b: a.name < b.name);
      clients = choosing |> lib.filter (client: client.passwordHash != null);
      without = choosing |> lib.filter (client: client.passwordHash == null) |> map (client: client.name);
    in {
      # Not assertions: the server works, and what is missing is on other hosts,
      # which shouldn't keep this one from being rebuilt.
      warnings =
        lib.optional (choosing == []) ''
          sys.restic.server: no host backs up to ${host.name}, so its server has no accounts.
          Include `den.aspects.sys.restic.client` on one with `server = "${host.name}"`, or remove the server.
        ''
        ++ lib.optional (without != []) ''
          sys.restic.server: these hosts chose ${host.name}, but can't back up to it yet, as they have no password: ${lib.concatStringsSep ", " without}.
          Run `just restic-secret <host>`, set the `serverPasswordHash` it prints, and rebuild ${host.name} again.
        '';

      networking.firewall = amanako.lib.listenFirewall listener;

      services.restic.server = {
        enable = true;
        listenAddress = amanako.lib.listenHostPort listener;
        inherit (cfg) dataDir;
        appendOnly = true;
        # Each host only reaches the directory with its own name.
        privateRepos = true;
        # The accounts, a line `<host>:<hash>` each. The hashes are of long random
        # passwords, so the store may hold them.
        htpasswd-file =
          clients
          |> map (client: "${client.name}:${client.passwordHash}")
          |> lib.concatLines
          |> pkgs.writeText "restic-htpasswd";
      };

      systemd = {
        tmpfiles.settings.restic-server.${cfg.dataDir}.d = {
          user = "restic";
          group = "restic";
          mode = "0700";
        };

        services = {
          restic-rest-server.unitConfig.RequiresMountsFor = [cfg.dataDir];

          # Reading the dates of the files takes no password.
          restic-server-age = {
            description = "Look for hosts that stopped backing up";
            unitConfig.RequiresMountsFor = [cfg.dataDir];
            serviceConfig = {
              Type = "oneshot";
              User = "restic";
              Group = "restic";
              RuntimeDirectory = runtimeDir;
              RuntimeDirectoryPreserve = true;
            };
            path = [pkgs.coreutils pkgs.findutils];
            script = ''
              # One line for each host whose newest backup is too old.
              report=
              for client in ${lib.escapeShellArgs (map (client: client.name) clients)}; do
                newest=$(find ${lib.escapeShellArg cfg.dataDir}/"$client"/snapshots -type f -printf '%T@\n' 2>/dev/null | sort -n | tail -n 1)
                if [[ -z $newest ]]; then
                  report+="$client has never backed up."$'\n'
                else
                  days=$(( ($(date +%s) - ''${newest%.*}) / 86400 ))
                  if (( days >= ${toString cfg.maxAge} )); then
                    report+="$client last backed up $days days ago."$'\n'
                  fi
                fi
              done

              cd "$RUNTIME_DIRECTORY"
              if [[ -z $report ]]; then
                rm -f pending report
              elif [[ ! -e pending ]]; then
                # This host may just have woken up. Give the others until the next
                # run to catch up.
                touch pending
              else
                printf '%s' "$report" > report
                printf '%s' "$report" >&2
                exit 1
              fi
            '';
          };
        };

        # Monotonic, so time spent asleep doesn't count.
        timers.restic-server-age = {
          description = "Look for hosts that stopped backing up";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "1h";
            OnUnitActiveSec = "1h";
          };
        };
      };
    };
  };
}
