# Tests for `niri.niriSettingsCollector`: how niriSettings contributions merge
# (via `amanako.lib.strictMerge`), and which disagreements become assertions.
{
  lib,
  amanako,
  den,
  ...
}: {
  perSystem = {
    pkgs,
    inputs',
    ...
  }: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    collector =
      (import ../den/aspects/ui/niri/settings/general/niri-settings-collector.nix {
        inherit amanako den;
        niri = {};
      }).niri.niriSettingsCollector.hm;

    collect = niriSettings:
      collector {
        inherit niriSettings lib inputs';
        config = {};
        # A user including nothing, so without stylix's colours.
        host.__pathSetByScope = {};
        user.id_hash = "user";
      };

    settingsOf = contributions: (collect contributions).programs.niri.settings;

    messagesOf = contributions: (collect contributions).assertions |> map (assertion: assertion.message);

    bind = action: {action.${action} = [];};
  in {
    checks.niri-settings-collector = mkEvalTests "niri-settings-collector" {
      testConcatenatesAndDedupesLists = {
        expr = (settingsOf [{spawn-at-startup = ["a" "b"];} {spawn-at-startup = ["b" "c"];}]).spawn-at-startup;
        expected = ["a" "b" "c"];
      };

      testDeepMergesAttrsets = {
        expr =
          (settingsOf [
            {input.keyboard.xkb.layout = "us";}
            {input.touchpad.tap = true;}
          ])
          .input;
        expected = {
          keyboard.xkb.layout = "us";
          touchpad.tap = true;
        };
      };

      testAgreeingScalarsPass = {
        expr = messagesOf [{prefer-no-csd = true;} {prefer-no-csd = true;}];
        expected = [];
      };

      testConflictingNestedScalarsAssert = {
        expr =
          messagesOf [{input.keyboard.xkb.layout = "us";} {input.keyboard.xkb.layout = "de";}]
          |> map (lib.hasInfix "disagree on `input.keyboard.xkb.layout`");
        expected = [true];
      };

      testConflictingScalarsAssert = {
        expr =
          messagesOf [{prefer-no-csd = true;} {prefer-no-csd = false;}]
          |> map (lib.hasInfix "disagree on `prefer-no-csd`");
        expected = [true];
      };

      testSameKeybindSameActionPasses = {
        expr = messagesOf [{binds."Mod+Q" = bind "close-window";} {binds."Mod+Q" = bind "close-window";}];
        expected = [];
      };

      testKeybindWithSeveralActionsAsserts = {
        expr =
          messagesOf [{binds."Mod+Q" = bind "close-window";} {binds."Mod+Q" = bind "quit";}]
          |> map (lib.hasInfix ''disagree on `binds."Mod+Q".action`'');
        expected = [true];
      };

      # An action's arguments are part of the leaf: two `spawn` commands on
      # one key conflict instead of being concatenated.
      testKeybindWithDifferentArgumentsAsserts = {
        expr =
          messagesOf [
            {binds."Mod+T".action.spawn = ["kitty"];}
            {binds."Mod+T".action.spawn = ["foot"];}
          ]
          |> lib.length;
        expected = 1;
      };

      # The conflicting keybind keeps one action, so niri's own type check
      # does not fail before the assertion can report the conflict.
      testConflictingKeybindKeepsOneAction = {
        expr =
          (settingsOf [{binds."Mod+Q" = bind "close-window";} {binds."Mod+Q" = bind "quit";}])
          .binds
          ."Mod+Q"
          .action
          |> lib.attrNames;
        expected = ["close-window"];
      };
    };
  };
}
