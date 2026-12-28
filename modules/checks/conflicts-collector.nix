# Tests for `basic.conflicts-collector`: how hostConflicts contributions become
# NixOS assertions and warnings, including the type check on what function
# entries return.
{lib, ...}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    # The collector validates resolved entries against the quirk's own type.
    den.quirks.hostConflicts.type =
      (import ../den/quirks/conflicts/host-conflicts.nix {inherit lib;}).den.quirks.hostConflicts.type;

    collector =
      (import ../den/aspects/basic/conflicts-collector.nix {
        inherit den;
        # The collector also prints warnings during evaluation; keep the ones
        # made up here out of `nix flake check`'s output.
        lib = lib // {warn = _: value: value;};
      })
      .den
      .aspects
      .basic
      .conflicts-collector
      .nixos;

    collect = hostConflicts:
      (collector {
        inherit hostConflicts;
        host.name = "test";
        config.answer = 42;
      })
      .config;

    entry = attrs:
      {
        subject = ["test.subject"];
        target = ["test.target"];
        message = "broken";
      }
      // attrs;

    assertionsOf = conflicts: collect [{assertions = conflicts;}] |> (c: c.assertions);
  in {
    checks.conflicts-collector = mkEvalTests "conflicts-collector" {
      testStaticEntry = {
        expr = assertionsOf [(entry {assertion = false;})];
        expected = [
          {
            assertion = false;
            message = "broken";
          }
        ];
      };

      testFunctionEntryGetsHost = {
        expr =
          assertionsOf [({host, ...}: [(entry {assertion = host.name == "test";})])]
          |> map (a: a.assertion);
        expected = [true];
      };

      testFunctionEntryGetsConfig = {
        expr =
          assertionsOf [({config, ...}: [(entry {assertion = config.answer == 42;})])]
          |> map (a: a.assertion);
        expected = [true];
      };

      testMessageFunctionGetsSubjectAndTarget = {
        expr =
          assertionsOf [
            (entry {
              assertion = false;
              message = {
                subject,
                target,
              }: "${lib.head subject} vs ${lib.head target}";
            })
          ]
          |> map (a: a.message);
        expected = ["test.subject vs test.target"];
      };

      testEntriesFromSeveralAspects = {
        expr =
          collect [
            {assertions = [(entry {assertion = true;})];}
            {assertions = [(_: [(entry {assertion = false;})])];}
          ]
          |> (c: c.assertions |> map (a: a.assertion));
        expected = [true false];
      };

      testWarnings = {
        expr = collect [{warnings = [(entry {message = "careful";})];}] |> (c: c.warnings);
        expected = ["careful"];
      };

      # NixOS reads only `assertion` of an assertion that holds, so force just
      # that: a mistyped field must still fail.
      testMistypedFieldFromFunctionThrows = {
        expr = throws (assertionsOf [
            (_: [
              (entry {
                assertion = true;
                target = "not a list";
              })
            ])
          ]
          |> map (a: a.assertion));
        expected = true;
      };

      testWellTypedFunctionEntryDoesNotThrow = {
        expr = throws (assertionsOf [(_: [(entry {assertion = true;})])] |> map (a: a.assertion));
        expected = false;
      };
    };
  };
}
