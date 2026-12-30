# Tests for SSH aliases: the entries `security.ssh.with-peers` makes of `sshPeers`
# records, and which side publishes the record of Forgejo's SSH server.
{
  lib,
  amanako,
  den,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    peers =
      (import ../den/aspects/security/ssh-with-peers.nix {inherit amanako den lib;})
      .den
      .aspects
      .security
      .ssh
      .with-peers
      .hm;

    base =
      (import ../den/aspects/sys/forgejo/with-ssh.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .forgejo
      .with-ssh;

    exposure =
      (import ../den/aspects/sys/tailscale-exposure/forgejo-ssh.nix {inherit amanako den lib;})
      .den
      .aspects
      .sys
      .tailscale-exposure
      .forgejo-ssh;

    recordFrom = included: value: {
      value =
        {
          user = null;
          port = null;
        }
        // value;
      source.host = {
        name = "box";
        settings.security.ssh.loginUser = "ana";
        id_hash = "box";
        __pathSetByScope.box = lib.genAttrs included (_: true);
      };
    };

    record = recordFrom ["security/ssh"];

    evalPeers = records:
      peers {
        host.name = "laptop";
        sshPeers = records |> map record;
      };

    failures = result: result.assertions |> lib.filter (assertion: !assertion.assertion) |> lib.length;

    published = ssh: let
      host = {
        name = "box";
        settings = {
          security.tailscale.domain = "box.tail000000.ts.net";
          sys = {
            forgejo = {
              user = "git";
              with-ssh = ssh;
            };
            tailscale-exposure.forgejo-ssh.outwardPort = 2022;
          };
        };
      };
    in {
      base = base.sshPeers {inherit host;};
      exposure = exposure.sshPeers {inherit host;};
    };
  in {
    checks.ssh-peers = mkEvalTests "ssh-peers" {
      testDefaults = {
        expr =
          (evalPeers [
            {
              alias = "box-lan";
              address = "192.0.2.1";
            }
          ])
          .programs
          .ssh
          .settings;
        expected.box-lan = {
          hostname = "192.0.2.1";
          user = "ana";
        };
      };

      # A service's own SSH server, at an address the host's server has too.
      testOwnUserAndPort = {
        expr = let
          result = evalPeers [
            {
              alias = "box-lan";
              address = "192.0.2.1";
            }
            {
              alias = "forge";
              address = "192.0.2.1";
              user = "git";
              port = 2222;
            }
          ];
        in {
          inherit (result.programs.ssh.settings) forge;
          inherit (result) warnings;
          failures = failures result;
        };
        expected = {
          forge = {
            hostname = "192.0.2.1";
            user = "git";
            port = 2222;
          };
          warnings = [];
          failures = 0;
        };
      };

      # `core.hardware.static-ipv4` publishes an address without a server too.
      testHostWithoutServer = {
        expr =
          (peers {
            host.name = "laptop";
            sshPeers =
              [
                {
                  alias = "box-lan";
                  address = "192.0.2.1";
                }
                {
                  alias = "forge";
                  address = "192.0.2.1";
                  user = "git";
                }
              ]
              |> map (recordFrom []);
          })
          .programs
          .ssh
          .settings
          |> lib.attrNames;
        expected = ["forge"];
      };

      testRepeatedAliasFails = {
        expr = failures (evalPeers (["192.0.2.1" "192.0.2.2"]
          |> map (address: {
            alias = "forge";
            inherit address;
          })));
        expected = 1;
      };

      testForgejoWithoutAlias = {
        expr = published {
          alias = null;
          endpoint = null;
        };
        expected = {
          base = [];
          exposure = [];
        };
      };

      testForgejoThroughExposure = {
        expr = published {
          alias = "forge";
          endpoint = null;
        };
        expected = {
          base = [];
          exposure = [
            {
              alias = "forge";
              address = "box.tail000000.ts.net";
              port = 2022;
              user = "git";
            }
          ];
        };
      };

      testForgejoEndpointWins = {
        expr = published {
          alias = "forge";
          endpoint = {
            domain = "ssh.example.com";
            port = 22;
          };
        };
        expected = {
          base = [
            {
              alias = "forge";
              address = "ssh.example.com";
              port = 22;
              user = "git";
            }
          ];
          exposure = [];
        };
      };
    };
  };
}
