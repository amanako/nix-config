# Tests for `sys.restic.client`: where it reads files from with and without
# impermanence and snapshots, the checks on what is excluded, and the server it
# picks from `resticServers`.
{
  lib,
  amanako,
  den,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    client =
      (import ../den/aspects/sys/restic/client.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .restic
      .client
      .nixos;

    userExcludes =
      (import ../den/aspects/sys/restic/user-excludes.nix {inherit amanako lib;})
      .den
      .aspects
      .sys
      .restic
      .client
      .user-excludes
      .provides
      .to-hosts
      .nixos;

    server =
      (import ../den/aspects/sys/restic/server.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .restic
      .server
      .nixos;

    # Accounts and warnings of the server on `box`, given `{<host> = <hash>;}`.
    evalServer = clients: let
      result = server {
        inherit pkgs;
        host = {
          name = "box";
          settings.sys.restic.server = {
            listenAddress = "127.0.0.1";
            listenPort = 8200;
            dataDir = "/data";
            maxAge = 3;
            keep = {
              daily = 7;
              weekly = 5;
              monthly = 12;
            };
          };
        };
        resticClients =
          clients
          |> lib.mapAttrsToList (name: passwordHash: {
            value = {
              server = "box";
              inherit passwordHash;
            };
            source.host = {inherit name;};
          })
          |> lib.concat [
            {
              value = {
                server = "other";
                passwordHash = "x";
              };
              source.host.name = "elsewhere";
            }
          ];
      };
    in {
      accounts = result.services.restic.server.htpasswd-file.text;
      warnings = lib.length result.warnings;
    };

    failures = result: result.assertions |> lib.filter (assertion: !assertion.assertion) |> lib.length;

    snapshots =
      (import ../den/aspects/sys/restic/client-with-btrfs-snapshots.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .restic
      .client
      .with-btrfs-snapshots
      .nixos;

    # `/persist` is of type `fsType`, below a root of another one.
    mkConfig = fsType: {
      users.users.ana.home = "/home/ana";
      fileSystems = {
        "/" = {
          mountPoint = "/";
          fsType = "ext4";
        };
        "/persist" = {
          mountPoint = "/persist";
          inherit fsType;
        };
      };
    };
    config = mkConfig "btrfs";

    mkHost = {
      impermanence ? true,
      mountHomeDir ? false,
      snapshot ? false,
      server ? "box",
      serverPasswordHash ? "hash",
    }: {
      name = "test";
      # What `amanako.lib.includesAspect` reads.
      id_hash = "test";
      __pathSetByScope.test =
        lib.optionalAttrs impermanence {"core/impermanence" = true;}
        // lib.optionalAttrs snapshot {"sys/restic/client/with-btrfs-snapshots" = true;};
      users.ana.userName = "ana";
      settings = {
        core = lib.optionalAttrs impermanence {
          impermanence = {
            persistenceDir = "/persist";
            inherit mountHomeDir;
          };
        };
        sys.restic.client = {
          inherit server serverPasswordHash;
          interval = 20;
          repositoryPasswordFile = null;
          with-btrfs-snapshots.subvolumes = ["/persist"] ++ lib.optional mountHomeDir "/home";
        };
      };
    };

    evalClient = {
      host ? {},
      excludes ? [],
      direct ? [],
      servers ? ["box"],
    }: let
      result = client {
        inherit config pkgs;
        host = mkHost host;
        backupPaths = [
          {
            paths = ["/var/lib/a" "/var/lib/b"];
            persisted = true;
          }
          {
            paths = direct;
            persisted = false;
          }
        ];
        backupExcludeHost = [{paths = excludes;}];
        resticServers =
          servers
          |> map (name: {
            value.url = "http://${name}:8200/";
            source.host = {inherit name;};
          });
      };
    in {
      paths = result.environment.etc."restic-client/paths".text |> lib.trim |> lib.splitString "\n";
      excludes = (result.services.restic.backups |> lib.attrValues |> lib.head).exclude |> lib.drop 3;
      failures = failures result;
      warnings = lib.length result.warnings;
    };

    evalUser = {
      host ? {},
      excludes,
    }: let
      result = userExcludes {
        inherit config;
        host = mkHost host;
        user.userName = "ana";
        backupExcludeUser = [{paths = excludes;}];
        persistUser = [
          {
            directories = ["Downloads" {directory = ".local/share/Steam";}];
            files = [".bash_history"];
          }
        ];
      };
    in {
      excludes = result.services.restic.backups.box.exclude;
      failures = failures result;
    };
  in {
    checks.restic = mkEvalTests "restic" {
      testImpermanence = {
        expr = evalClient {excludes = ["/var/lib/b/cache"];};
        expected = {
          paths = ["/persist"];
          excludes = ["/persist/old_roots" "/persist/var/lib/b/cache"];
          failures = 0;
          # On btrfs, but without snapshots.
          warnings = 1;
        };
      };

      # `/home` is a subvolume of its own then.
      testSnapshotsWithHome = {
        expr = evalClient {
          host = {
            snapshot = true;
            mountHomeDir = true;
          };
          excludes = ["/var/lib/b"];
        };
        expected = {
          paths = ["/persist/.backup" "/home/.backup"];
          excludes = ["/persist/.backup/old_roots" "/persist/.backup/var/lib/b"];
          failures = 0;
          warnings = 0;
        };
      };

      testWithoutImpermanence = {
        expr = evalClient {
          host.impermanence = false;
          direct = ["/mnt/photos"];
          # Not checked: homes are backed up whole.
          excludes = ["/home/ana/big"];
        };
        expected = {
          paths = ["/var/lib/a" "/var/lib/b" "/mnt/photos" "/home/ana"];
          excludes = ["/home/ana/big"];
          failures = 0;
          warnings = 0;
        };
      };

      # Data outside `persistenceDir` is read from where it is.
      testDirectPathWithImpermanence = {
        expr = evalClient {
          direct = ["/mnt/photos"];
          excludes = ["/mnt/photos/raw"];
        };
        expected = {
          paths = ["/persist" "/mnt/photos"];
          excludes = ["/persist/old_roots" "/mnt/photos/raw"];
          failures = 0;
          warnings = 1;
        };
      };

      testUnknownExcludeFails = {
        # Not below `/var/lib/a`, only sharing its beginning.
        expr = (evalClient {excludes = ["/var/lib/ab"];}).failures;
        expected = 1;
      };

      testNoHashFails = {
        expr = (evalClient {host.serverPasswordHash = null;}).failures;
        expected = 1;
      };

      testNoServerFails = {
        expr = (evalClient {servers = [];}).failures;
        expected = 1;
      };

      testOtherServerFails = {
        expr = (evalClient {servers = ["other"];}).failures;
        expected = 1;
      };

      testTwoUrlsFail = {
        expr = (evalClient {servers = ["box" "box"];}).failures;
        expected = 1;
      };

      testItselfFails = {
        expr =
          (evalClient {
            host.server = "test";
            servers = ["test"];
          })
          .failures;
        expected = 1;
      };

      testServerAccounts = {
        expr = evalServer {
          b = "hash-b";
          a = "hash-a";
        };
        expected = {
          accounts = "a:hash-a\nb:hash-b\n";
          warnings = 0;
        };
      };

      testServerWithoutClientsWarns = {
        expr = evalServer {};
        expected = {
          accounts = "";
          warnings = 1;
        };
      };

      # The others still get their account.
      testServerNamesClientWithoutPassword = {
        expr = evalServer {
          a = "hash-a";
          b = null;
        };
        expected = {
          accounts = "a:hash-a\n";
          warnings = 1;
        };
      };

      testSnapshotNeedsBtrfs = {
        expr =
          ["btrfs" "auto" "ext4"]
          |> map (fsType:
            failures (snapshots {
              config = mkConfig fsType;
              host = mkHost {snapshot = true;};
              inherit pkgs;
            }));
        expected = [0 0 1];
      };

      testUserExcludes = {
        expr = evalUser {
          host.snapshot = true;
          excludes = ["Downloads" ".local/share/Steam/steamapps/common"];
        };
        expected = {
          excludes = ["/persist/.backup/home/ana/Downloads" "/persist/.backup/home/ana/.local/share/Steam/steamapps/common"];
          failures = 0;
        };
      };

      testUserTypoFails = {
        expr = (evalUser {excludes = ["Donwloads"];}).failures;
        expected = 1;
      };

      testUserExcludesUncheckedWithHome = {
        expr = evalUser {
          host = {
            snapshot = true;
            mountHomeDir = true;
          };
          excludes = ["Videos"];
        };
        expected = {
          excludes = ["/home/.backup/ana/Videos"];
          failures = 0;
        };
      };
    };
  };
}
