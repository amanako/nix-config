# Tests for `amanako.lib.mergePersistence` (modules/den/lib/persistence.nix),
# which both persistence collectors fold their quirk with.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;
    inherit (amanako.lib) mergePersistence;
  in {
    checks.persistence = mkEvalTests "persistence" {
      testNothing = {
        expr = mergePersistence [];
        expected = {
          directories = [];
          files = [];
        };
      };

      testConcatenatesInOrder = {
        expr = mergePersistence [
          {
            directories = ["a"];
            files = ["f"];
          }
          {
            directories = ["b"];
            files = [];
          }
        ];
        expected = {
          directories = ["a" "b"];
          files = ["f"];
        };
      };

      # Two aspects persisting the same path, as a string or with the same
      # unset attributes, give one entry.
      testDropsDuplicatesAndUnsetAttributes = {
        expr =
          (mergePersistence [
            {
              directories = [
                "a"
                {
                  directory = "b";
                  mode = "0700";
                  user = null;
                  group = null;
                }
              ];
              files = [];
            }
            {
              directories = [
                "a"
                {
                  directory = "b";
                  mode = "0700";
                  user = null;
                  group = null;
                }
              ];
              files = [];
            }
          ])
          .directories;
        expected = [
          "a"
          {
            directory = "b";
            mode = "0700";
          }
        ];
      };
    };
  };
}
