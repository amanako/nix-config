# Tests for `core.impermanence`: it needs exactly one aspect resetting the root
# (the `rootReset` quirk) and none that can't.
{lib, ...}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    evaluate = rootReset:
      (import ../den/aspects/core/impermanence/impermanence.nix {
        inherit lib;
        # Only read by parts of the aspect that aren't tested here.
        den = {};
        inputs = {};
      })
      .den
      .aspects
      .core
      .impermanence
      .nixos {
        inherit lib rootReset;
        host.settings.core.impermanence = {
          persistenceDir = "/persist";
          mountHomeDir = true;
        };
      };

    failuresOf = rootReset:
      (evaluate rootReset).assertions
      |> lib.filter (assertion: !assertion.assertion)
      |> map (assertion: assertion.message);

    reports = text: messages: lib.length messages == 1 && lib.hasInfix text (lib.head messages);

    resetting = by: {
      inherit by;
      resets = true;
      reason = null;
    };
    blocking = {
      by = "layout";
      resets = false;
      reason = "it has no snapshots";
    };
  in {
    checks.impermanence = mkEvalTests "impermanence" {
      testOneResetting = {
        expr = failuresOf [(resetting "a")];
        expected = [];
      };

      testNothingResetting = {
        expr = failuresOf [] |> reports "nothing resets the root";
        expected = true;
      };

      testBlockingGivesItsReason = {
        expr = failuresOf [blocking] |> reports "layout can't reset the root at boot: it has no snapshots.";
        expected = true;
      };

      testBlockingNextToResetting = {
        expr = failuresOf [(resetting "a") blocking] |> reports "layout can't reset";
        expected = true;
      };

      testTwoResetting = {
        expr = failuresOf [(resetting "a") (resetting "b")] |> reports "`a`, `b` each reset the root";
        expected = true;
      };

      # Marked anyway, nixpkgs' own check on missing file systems would fail
      # before the messages above are shown.
      testFileSystemsMarkedOnlyWhenUsable = {
        expr =
          [[(resetting "a")] [] [blocking]]
          |> map (rootReset: lib.attrNames (evaluate rootReset).fileSystems);
        expected = [["/home" "/persist"] [] []];
      };
    };
  };
}
