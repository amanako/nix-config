# Tests for `sys.restic.client`: where it reads files from with and without
# impermanence, the checks on what is excluded, and the server it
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

    config.users.users.ana.home = "/home/ana";

    mkHost = {
      impermanence ? true,
      mountHomeDir ? false,
      server ? "box",
      serverPasswordHash ? "hash",
    }: {
      name = "test";
      # What `amanako.lib.includesAspect` reads.
      id_hash = "test";
      __pathSetByScope.test =
        lib.optionalAttrs impermanence {"core/impermanence" = true;};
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
      excludes = lib.drop 3 (lib.head (lib.attrValues result.services.restic.backups)).exclude;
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
    };
  };
}
