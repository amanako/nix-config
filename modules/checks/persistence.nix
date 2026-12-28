# Tests for `amanako.lib.mergePersistence` (modules/den/lib/persistence.nix),
# which both persistence collectors fold their quirk with.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    merge = amanako.lib.mergePersistence "persistTest";

    # As the quirk's type leaves an attrset entry: unset attributes are null.
    dir = directory: attrs:
      {
        inherit directory;
        user = null;
        group = null;
        mode = null;
      }
      // attrs;

    directories = list: {
      directories = list;
      files = [];
    };

    failures = result: result.assertions |> lib.filter (assertion: !assertion.assertion);
  in {
    checks.persistence = mkEvalTests "persistence" {
      testNothing = {
        expr = merge [];
        expected = {
          directories = [];
          files = [];
          assertions = [];
        };
      };

      testConcatenatesInFirstNamedOrder = {
        expr = removeAttrs (merge [
          {
            directories = ["b" "a"];
            files = ["f"];
          }
          (directories ["a" "c"])
        ]) ["assertions"];
        expected = {
          directories = ["b" "a" "c"];
          files = ["f"];
        };
      };

      # A plain path and the same path with a mode agree.
      testMergesEntriesOfOnePath = {
        expr = let
          result = merge [
            (directories ["a"])
            (directories [(dir "a" {mode = "0700";})])
            (directories [(dir "b" {})])
          ];
        in {
          inherit (result) directories;
          failures = lib.length (failures result);
        };
        expected = {
          directories = [
            {
              directory = "a";
              mode = "0700";
            }
            "b"
          ];
          failures = 0;
        };
      };

      # Two modes for one path fail, naming it, instead of reaching impermanence
      # as two entries.
      testConflictingModesFail = {
        expr =
          merge [
            (directories [(dir "/var/lib/x" {mode = "0700";})])
            (directories [(dir "/var/lib/x" {mode = "0750";})])
          ]
          |> failures
          |> map (assertion: lib.hasInfix "/var/lib/x" assertion.message);
        expected = [true];
      };
    };
  };
}
