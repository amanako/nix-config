# Tests for `amanako.lib.mkSopsConfig` (modules/den/lib/sops-config.nix): who
# each secrets directory is encrypted for.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    mkUser = userName: attrs:
      {
        inherit userName;
        isPrimaryUser = true;
      }
      // attrs
      // {
        sops =
          {
            agePublicKey = "age1${userName}";
            managesServers = false;
          }
          // attrs.sops or {};
      };

    mkHost = name: deviceType: users: {
      inherit name;
      users = users |> map (user: lib.nameValuePair user.userName user) |> lib.listToAttrs;
      settings = {
        core.hardware = {inherit deviceType;};
        security.sops.publicKey = "age1${name}";
      };
    };

    # Directory -> recipient keys, read back from the rendered rules.
    rulesOf = hosts:
      amanako.lib.mkSopsConfig hosts
      |> lib.splitString "- path_regex: ^assets/"
      |> lib.tail
      |> map (rule:
        lib.nameValuePair (rule |> lib.splitString "/secrets/" |> lib.head) (
          lib.splitString "\n" rule
          |> map (builtins.match " *- (age1[a-z0-9]+) # .*")
          |> lib.filter (match: match != null)
          |> map lib.head
        ))
      |> lib.listToAttrs;

    admin = mkUser "admin" {sops.managesServers = true;};
  in {
    checks.sops-config = mkEvalTests "sops-config" {
      testHostAndItsPrimaryUsers = {
        expr = rulesOf [(mkHost "pc" "desktop" [(mkUser "a" {}) (mkUser "b" {isPrimaryUser = false;})])];
        expected = {
          "hosts/pc" = ["age1pc" "age1a"];
          "users/a" = ["age1a"];
          "users/b" = ["age1b"];
        };
      };

      testServerAcceptsOnlySignedUpUsers = {
        expr =
          (rulesOf [
            (mkHost "pc" "desktop" [admin])
            (mkHost "laptop" "laptop" [(mkUser "other" {})])
            (mkHost "box" "server" [(mkUser "local" {})])
          ])
          ."hosts/box";
        expected = ["age1box" "age1local" "age1admin"];
      };

      testSigningUpGivesNoAccessToOtherDevices = {
        expr = (rulesOf [(mkHost "pc" "desktop" [admin]) (mkHost "laptop" "laptop" [])])."hosts/laptop";
        expected = ["age1laptop"];
      };

      testNonPrimaryUserCannotSignUp = {
        expr =
          (rulesOf [
            (mkHost "pc" "desktop" [(admin // {isPrimaryUser = false;})])
            (mkHost "box" "server" [])
          ])
          ."hosts/box";
        expected = ["age1box"];
      };

      testAdminOnServerListedOnce = {
        expr = (rulesOf [(mkHost "box" "server" [admin])])."hosts/box";
        expected = ["age1box" "age1admin"];
      };

      testEntitiesWithoutKeyAreLeftOut = {
        expr = rulesOf [
          ((mkHost "pc" "desktop" [(mkUser "a" {sops.agePublicKey = null;})]) // {settings = {};})
        ];
        expected = {};
      };
    };
  };
}
