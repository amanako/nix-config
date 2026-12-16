# Helpers shared by the check modules in this folder.
#
# The checks are unit tests: each imports a collector's file by relative path
# and calls its class lambda with synthetic quirk data; no host is evaluated.
# The path import is deliberate. den keeps the raw lambda only behind internal
# attributes (`__contentValues`), and a moved collector makes the import fail
# loudly rather than skipping the tests.
{
  lib,
  pkgs,
}: {
  # Turn a set of `lib.runTests` cases into a check derivation.
  #
  # Every case is evaluated while the flake is evaluated; the derivation only
  # reports the outcome. It builds an empty output when all cases pass, and
  # otherwise prints each failing case (expected vs. actual) and fails, so
  # `nix flake check` lists every failure instead of stopping at the first.
  mkEvalTests = name: tests: let
    failures = lib.runTests tests;

    report =
      failures
      |> map (failure: ''
        ${failure.name}
          expected: ${lib.generators.toPretty {multiline = false;} failure.expected}
          actual:   ${lib.generators.toPretty {multiline = false;} failure.result}
      '')
      |> lib.concatStringsSep "\n"
      |> pkgs.writeText "${name}-failures";
  in
    if failures == []
    then pkgs.runCommandLocal "${name}-tests" {} "touch $out"
    else
      pkgs.runCommandLocal "${name}-tests" {} ''
        echo "${toString (lib.length failures)} of ${toString (lib.length (lib.attrNames tests))} ${name} tests failed:"
        cat ${report}
        exit 1
      '';

  # Whether evaluating `value` completely throws. Only `throw` and failed
  # `assert`s are caught; other errors (e.g. a missing attribute) still abort
  # evaluation, so pair every "throws" case with a passing one.
  throws = value: !(builtins.tryEval (builtins.deepSeq value value)).success;
}
