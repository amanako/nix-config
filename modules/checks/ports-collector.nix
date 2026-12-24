# Tests for `basic.ports-collector`: which `ports` claims clash, by port,
# transport and overlapping scope, and the `any` claims it derives from the
# firewall.
{lib, ...}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    collector =
      (import ../den/aspects/basic/ports-collector.nix {inherit lib;})
      .den
      .aspects
      .basic
      .ports-collector
      .nixos;

    noFirewall = {
      enable = true;
      allowedTCPPorts = [];
      allowedUDPPorts = [];
      interfaces = {};
    };

    assertionsWith = firewall: ports:
      (collector {
        inherit ports;
        config.networking.firewall = noFirewall // firewall;
      })
      .assertions;

    assertionsOf = assertionsWith {};

    claim = owner: attrs:
      {
        port = 8003;
        scope = "local";
        transport = "tcp";
        inherit owner;
        description = "test";
      }
      // attrs;
  in {
    checks.ports-collector = mkEvalTests "ports-collector" {
      testNoClaims = {
        expr = assertionsOf [];
        expected = [];
      };

      testDistinctPorts = {
        expr = assertionsOf [(claim "a" {}) (claim "b" {port = 8004;})];
        expected = [];
      };

      testSamePortOtherTransport = {
        expr = assertionsOf [(claim "a" {}) (claim "b" {transport = "udp";})];
        expected = [];
      };

      testSamePortClashes = {
        expr =
          assertionsOf [(claim "sys.cloudflared.forgejo" {}) (claim "sys.tailscale-exposure.forgejo" {})]
          |> map (a: {
            inherit (a) assertion;
            namesBoth = lib.hasInfix "sys.cloudflared.forgejo (local: test), sys.tailscale-exposure.forgejo (local: test)" a.message;
            namesPort = lib.hasInfix "Port tcp/8003 " a.message;
          });
        expected = [
          {
            assertion = false;
            namesBoth = true;
            namesPort = true;
          }
        ];
      };

      testLocalAndTailnetCoexist = {
        expr = assertionsOf [(claim "a" {}) (claim "b" {scope = "tailnet";})];
        expected = [];
      };

      testAnyOverlapsEveryScope = {
        expr =
          [
            [(claim "a" {scope = "any";}) (claim "b" {})]
            [(claim "a" {scope = "any";}) (claim "b" {scope = "tailnet";})]
            [(claim "a" {scope = "any";}) (claim "b" {scope = "any";})]
          ]
          |> map (claims: assertionsOf claims |> builtins.length);
        expected = [1 1 1];
      };

      # Only claims that overlap another one are named: `local` and `tailnet`
      # both overlap `any`, so all three are, but a lone `tailnet` beside a
      # `local` is not.
      testNamesOnlyOverlappingClaims = {
        expr =
          [
            [(claim "a" {}) (claim "b" {scope = "tailnet";}) (claim "c" {scope = "any";})]
            [(claim "a" {}) (claim "b" {}) (claim "c" {scope = "tailnet";})]
          ]
          |> map (claims:
            assertionsOf claims
            |> map (a: ["a (" "b (" "c ("] |> map (name: lib.hasInfix name a.message)));
        expected = [
          [[true true true]]
          [[true true false]]
        ];
      };

      testOpenedPortAloneIsFine = {
        expr = assertionsWith {allowedTCPPorts = [22];} [];
        expected = [];
      };

      testOpenedPortClashesWithTailnet = {
        expr =
          assertionsWith {
            allowedTCPPorts = [443];
            interfaces.usb0 = {
              allowedTCPPorts = [443];
              allowedUDPPorts = [];
            };
          } [
            (claim "serve" {
              port = 443;
              scope = "tailnet";
            })
          ]
          |> map (a: lib.hasInfix "networking.firewall (any: opened on all interfaces, usb0)" a.message);
        expected = [true];
      };

      testOpenedUdpPortIsUdp = {
        expr = assertionsWith {allowedUDPPorts = [53];} [(claim "a" {port = 53;})] |> builtins.length;
        expected = 0;
      };

      testExplicitAnyOwnsOpenedPort = {
        expr = assertionsWith {allowedTCPPorts = [2222];} [
          (claim "ssh" {
            port = 2222;
            scope = "any";
          })
        ];
        expected = [];
      };

      testDisabledFirewallClaimsNothing = {
        expr =
          assertionsWith {
            enable = false;
            allowedTCPPorts = [443];
          } [
            (claim "serve" {
              port = 443;
              scope = "tailnet";
            })
          ];
        expected = [];
      };

      testOneAssertionPerClash = {
        expr =
          assertionsOf [(claim "a" {}) (claim "b" {}) (claim "c" {}) (claim "d" {port = 443;}) (claim "e" {port = 443;})]
          |> builtins.length;
        expected = 2;
      };
    };
  };
}
