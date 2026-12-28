# Tests for the two sides of the fleet's Anki sync: the accounts
# `sys.anki-sync-server` creates from `ankiSyncUsers`, and the server
# `utilities.anki.fleet-sync` picks from `ankiSyncServers`. Also where
# `utilities.anki.web-sync` (AnkiWeb) takes its key from.
{
  lib,
  amanako,
  den,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    server =
      (import ../den/aspects/sys/anki-sync-server/anki-sync-server.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .anki-sync-server
      .nixos;

    client =
      (import ../den/aspects/utilities/anki/fleet-sync.nix {inherit amanako den lib;})
      .den
      .aspects
      .utilities
      .anki
      .fleet-sync
      .hm;

    web =
      (import ../den/aspects/utilities/anki/web-sync.nix {inherit amanako den lib;})
      .den
      .aspects
      .utilities
      .anki
      .web-sync
      .hm;

    failures = assertions: assertions |> lib.filter (assertion: !assertion.assertion) |> lib.length;

    evalServer = {
      users,
      withSops ? true,
      passwordFiles ? {},
    }: let
      result = server {
        host = {
          name = "test";
          # What `amanako.lib.includesAspect` reads.
          id_hash = "test";
          __pathSetByScope.test = lib.optionalAttrs withSops {"security/sops" = true;};
          settings.sys.anki-sync-server =
            {
              listenAddress = "127.0.0.1";
              listenPort = 27701;
              dataDir = "/data";
              inherit passwordFiles;
            }
            // lib.optionalAttrs withSops {passwordsDir = "/secrets/anki-sync";};
        };
        config.sops.secrets = lib.genAttrs ["anki-sync-ana" "anki-sync-bo"] (name: {path = "/run/secrets/${name}";});
        ankiSyncUsers =
          (users
            |> map (username: {
              inherit username;
              server = "test";
            }))
          ++ [
            {
              username = "cy";
              server = "other";
            }
          ];
      };
    in {
      accounts =
        result.services.anki-sync-server.users
        |> map (user: lib.nameValuePair user.username user.passwordFile)
        |> lib.listToAttrs;
      secrets = result.sops.secrets or {} |> lib.mapAttrs (_: secret: secret.sopsFile);
      failures = failures result.assertions;
    };

    evalClient = {
      servers,
      withSops ? true,
      syncKeyFile ? null,
    }: let
      result = client {
        host = {
          id_hash = "test";
          __pathSetByScope.ana = lib.optionalAttrs withSops {"security/sops" = true;};
        };
        user = {
          id_hash = "ana";
          userName = "ana";
          settings.utilities.anki = {
            profileName = "cards";
            fleet-sync =
              {
                server = "box";
                inherit syncKeyFile;
              }
              // lib.optionalAttrs withSops {
                syncKey = {
                  sopsFile = "/secrets/anki-fleet-sync.yaml";
                  key = "key";
                  format = null;
                };
              };
          };
        };
        config.sops.secrets.anki-fleet-sync-key.path = "/run/key";
        ankiSyncServers =
          servers
          |> map (name: {
            value.url = "https://${name}/";
            source.host = {inherit name;};
          });
      };
    in {
      inherit (result.programs.anki.profiles.cards.sync) url username keyFile;
      usesSops = result ? sops;
      failures = failures result.assertions;
    };

    evalWeb = {
      withSops,
      syncKeyFile ? null,
    }: let
      result = web {
        host = {
          id_hash = "test";
          __pathSetByScope.ana = lib.optionalAttrs withSops {"security/sops" = true;};
        };
        user = {
          id_hash = "ana";
          userName = "ana";
          settings.utilities.anki = {
            profileName = "cards";
            web-sync =
              {inherit syncKeyFile;}
              // lib.optionalAttrs withSops {
                syncKey = {
                  sopsFile = "/secrets/anki-key.yaml";
                  key = "anki-key";
                  format = null;
                };
              };
          };
        };
        config.sops.secrets.anki-key.path = "/run/key";
      };
    in {
      inherit (result.programs.anki.profiles.cards.sync) keyFile;
      usesSops = result ? sops;
      failures = failures result.assertions;
    };
  in {
    checks.anki-sync = mkEvalTests "anki-sync" {
      testOneAccountPerUser = {
        expr = evalServer {users = ["bo" "ana" "bo"];};
        expected = {
          accounts = {
            ana = "/run/secrets/anki-sync-ana";
            bo = "/run/secrets/anki-sync-bo";
          };
          secrets = {
            anki-sync-ana = "/secrets/anki-sync/ana.yaml";
            anki-sync-bo = "/secrets/anki-sync/bo.yaml";
          };
          failures = 0;
        };
      };

      testOwnFileReplacesTheSecret = {
        expr = evalServer {
          users = ["ana" "bo"];
          passwordFiles.ana = "/own/ana";
        };
        expected = {
          accounts = {
            ana = "/own/ana";
            bo = "/run/secrets/anki-sync-bo";
          };
          secrets.anki-sync-bo = "/secrets/anki-sync/bo.yaml";
          failures = 0;
        };
      };

      testWithoutSopsNeedsAFilePerUser = {
        expr =
          (evalServer {
            users = ["ana" "bo"];
            withSops = false;
            passwordFiles.ana = "/own/ana";
          })
          .failures;
        expected = 1;
      };

      testWithoutSops = {
        expr = evalServer {
          users = ["ana"];
          withSops = false;
          passwordFiles.ana = "/own/ana";
        };
        expected = {
          accounts.ana = "/own/ana";
          secrets = {};
          failures = 0;
        };
      };

      testServerWithoutUsersFails = {
        expr = (evalServer {users = [];}).failures;
        expected = 1;
      };

      # The order of the servers doesn't matter.
      testClientUsesTheChosenServer = {
        expr = evalClient {servers = ["crate" "box"];};
        expected = {
          url = "https://box/";
          username = "ana";
          keyFile = "/run/key";
          usesSops = true;
          failures = 0;
        };
      };

      testClientOwnKeyFile = {
        expr =
          [true false]
          |> map (withSops: let
            result = evalClient {
              servers = ["box"];
              syncKeyFile = "/own/key";
              inherit withSops;
            };
          in {inherit (result) keyFile usesSops failures;});
        expected = lib.replicate 2 {
          keyFile = "/own/key";
          usesSops = false;
          failures = 0;
        };
      };

      testClientWithoutKeyFails = {
        expr =
          (evalClient {
            servers = ["box"];
            withSops = false;
          })
          .failures;
        expected = 1;
      };

      testClientWithoutItsServerFails = {
        expr = [[] ["crate"]] |> map (servers: (evalClient {inherit servers;}).failures);
        expected = [1 1];
      };

      testClientWithSeveralUrlsFails = {
        expr = (evalClient {servers = ["box" "box"];}).failures;
        expected = 1;
      };

      testWebKeyFromSops = {
        expr = evalWeb {withSops = true;};
        expected = {
          keyFile = "/run/key";
          usesSops = true;
          failures = 0;
        };
      };

      testWebOwnKeyFile = {
        expr =
          [true false]
          |> map (withSops:
            evalWeb {
              inherit withSops;
              syncKeyFile = "/own/key";
            });
        expected = lib.replicate 2 {
          keyFile = "/own/key";
          usesSops = false;
          failures = 0;
        };
      };

      testWebWithoutKeyFails = {
        expr = (evalWeb {withSops = false;}).failures;
        expected = 1;
      };
    };
  };
}
