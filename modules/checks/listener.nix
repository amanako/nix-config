# Tests for the listener helpers (modules/den/lib/listener.nix): the scope of a
# service's own port claim, when its port is opened, and the address other
# services connect to.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    inherit
      (amanako.lib)
      connectTo
      listenClaim
      listenFirewall
      listenHostPort
      listenOptions
      listenerOf'
      ;

    at = address: {
      inherit address;
      port = 80;
    };

    scopeOf = address:
      (listenClaim {
        listener = at address;
        owner = "test";
        name = "test";
      })
      .scope;

    # `listenFirewall` returns a `lib.mkIf`.
    opens = address: let
      rule = listenFirewall (at address);
    in
      rule.condition && rule.content.allowedTCPPorts == [80];
  in {
    checks.listener = mkEvalTests "listener" {
      testLoopbackIsLocal = {
        expr = ["127.0.0.1" "127.0.0.53" "::1" "localhost"] |> map scopeOf;
        expected = ["local" "local" "local" "local"];
      };

      testOtherAddressesAreAny = {
        expr = ["0.0.0.0" "::" "192.168.1.10"] |> map scopeOf;
        expected = ["any" "any" "any"];
      };

      testOnlyNonLoopbackIsOpened = {
        expr = ["127.0.0.1" "::1" "0.0.0.0" "192.168.1.10"] |> map opens;
        expected = [false false true true];
      };

      testHostPortBracketsIpv6 = {
        expr = ["127.0.0.1" "::1"] |> map (address: listenHostPort (at address));
        expected = ["127.0.0.1:80" "[::1]:80"];
      };

      testWildcardConnectsToLoopback = {
        expr = ["0.0.0.0" "::" "192.168.1.10" "127.0.0.1"] |> map (address: (connectTo (at address)).address);
        expected = ["127.0.0.1" "::1" "192.168.1.10" "127.0.0.1"];
      };

      testPrefixNamesOptions = {
        expr = {
          plain = lib.attrNames (listenOptions {
            name = "test";
            port = 80;
          });
          web = lib.attrNames (listenOptions {
            name = "test";
            port = 80;
            prefix = "web";
          });
          read = listenerOf' "web" {
            webAddress = "0.0.0.0";
            webPort = 8080;
          };
        };
        expected = {
          plain = ["listenAddress" "listenPort"];
          web = ["webAddress" "webPort"];
          read = {
            address = "0.0.0.0";
            port = 8080;
          };
        };
      };
    };
  };
}
