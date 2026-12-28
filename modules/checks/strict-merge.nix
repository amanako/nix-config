# Tests for `amanako.lib.strictMerge` (modules/den/lib/strict-merge.nix): the duplicate semantics
# collectors rely on instead of `lib.recursiveUpdate`.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    inherit (amanako.lib) strictMerge;

    merge = strictMerge {name = "test";};

    pathsOf = contributions: (merge contributions).conflicts |> map (conflict: conflict.path);
  in {
    checks.strict-merge = mkEvalTests "strict-merge" {
      testNoContributionsIsEmpty = {
        expr = merge [];
        expected = {
          value = {};
          conflicts = [];
          assertions = [];
        };
      };

      testDeepMergesDisjointKeys = {
        expr = (merge [{a.b = 1;} {a.c = 2;} {d = 3;}]).value;
        expected = {
          a = {
            b = 1;
            c = 2;
          };
          d = 3;
        };
      };

      # A repeat can be meaningful: this is a cubic Bézier curve.
      testKeepsRepeatsWithinOneContribution = {
        expr = (merge [{l = [0.22 1.0 0.36 1.0];}]).value.l;
        expected = [0.22 1.0 0.36 1.0];
      };

      testEqualListsWithRepeatsMergeToOne = {
        expr = (merge [{l = [1 2 1];} {l = [1 2 1];}]).value.l;
        expected = [1 2 1];
      };

      testConcatenatesAndDedupesLists = {
        expr = (merge [{l = [1 2];} {l = [2 3];}]).value.l;
        expected = [1 2 3];
      };

      testEqualLeavesPass = {
        expr = pathsOf [{a.b = "x";} {a.b = "x";}];
        expected = [];
      };

      testConflictingLeafReportsPath = {
        expr = pathsOf [{a.b = "x";} {a.b = "y";}];
        expected = [["a" "b"]];
      };

      # The first value is kept so evaluation reaches the assertion.
      testConflictKeepsFirstValue = {
        expr = (merge [{a = 1;} {a = 2;}]).value.a;
        expected = 1;
      };

      testMixedKindsConflict = {
        expr = pathsOf [{a = [1];} {a.b = 1;}];
        expected = [["a"]];
      };

      testHigherPriorityWins = {
        expr = merge [{a = lib.mkDefault 1;} {a = 2;} {a = lib.mkOverride 1500 3;}];
        expected = {
          value.a = 2;
          conflicts = [];
          assertions = [];
        };
      };

      testEqualPrioritiesStillConflict = {
        expr = pathsOf [{a = lib.mkDefault 1;} {a = lib.mkDefault 2;}];
        expected = [["a"]];
      };

      # The priority applies per key: only the overridden key is dropped.
      testPriorityOnAttrsetPushesDown = {
        expr =
          (merge [
            {
              a = lib.mkDefault {
                b = 1;
                c = 1;
              };
            }
            {a.b = 2;}
          ]).value;
        expected.a = {
          b = 2;
          c = 1;
        };
      };

      testOtherModuleSystemValuesAreLeaves = {
        expr = pathsOf [{a = lib.mkIf true {b = 1;};} {a.b = 1;}];
        expected = [["a"]];
      };

      testIsLeafKeepsValuesWhole = {
        expr =
          (strictMerge {
            name = "test";
            isLeaf = path: _: path == ["a"];
          } [{a.l = [1];} {a.l = [2];}])
          .conflicts
          |> map (conflict: conflict.path);
        expected = [["a"]];
      };

      testAssertionNamesQuirkAndPath = {
        expr =
          (merge [{a.b = 1;} {a.b = 2;}]).assertions
          |> map (assertion: !assertion.assertion && lib.hasInfix "test: contributions disagree on `a.b`" assertion.message);
        expected = [true];
      };
    };
  };
}
