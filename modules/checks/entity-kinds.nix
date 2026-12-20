# Tests for `amanako.lib.checkEntityKinds` (modules/den/lib/entity-kinds.nix):
# which inclusions are reported, on made-up aspects and quirks.
{
  amanako,
  den,
  lib,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    aspects = {
      hostOnly.nixos = throw "Only the presence of content may be read.";
      userOnly.hm = throw "Only the presence of content may be read.";
      both = {
        nixos = {};
        hm = {};
      };
      hostQuirk = {
        hm = {};
        hostData = [];
      };
      hostQuirkOnly.hostData = [];
      emptyHost.nixos = {};
      accountOnly.user = {};
      hostSettingsAndHm = {
        hostSettings = {};
        hm = {};
      };
      toHosts = {
        hm = {};
        provides.to-hosts.nixos = {};
        to-hosts.nixos = {};
      };
      toHostsAndQuirk = {
        hm = {};
        hostData = [];
        provides.to-hosts.nixos = {};
      };
      toUsers.provides.to-users.hm = {};
      group = {
        includes = [];
        nested.hm = {};
      };
      markedUser = {
        entityKinds = ["user"];
        nixos = {};
        hm = {};
      };
      markedBoth = {
        entityKinds = ["host" "user"];
        nixos = {};
      };
    };

    check = host: user:
      amanako.lib.checkEntityKinds {
        included = {
          host.box = host;
          user.ana = user;
        };
        inherit aspects;
        quirks = ["hostData" "userData"];
        quirkKinds = {
          hostData = "host";
          userData = "user";
        };
      };

    misplaced = host: user: (check host user).misplaced |> map (r: "${r.entity}: ${r.aspect}");
    ignored = host: user: (check host user).ignored |> map (r: "${r.aspect}: ${toString r.keys}");
  in {
    checks.entity-kinds = mkEvalTests "entity-kinds" {
      testRightPlace = {
        expr = misplaced ["hostOnly" "hostQuirkOnly" "toUsers"] ["userOnly" "group/nested"];
        expected = [];
      };

      testUserAspectOnHost = {
        expr = misplaced ["userOnly" "group/nested"] [];
        expected = ["box: userOnly" "box: group.nested"];
      };

      testHostAspectOnUser = {
        expr = misplaced [] ["hostOnly" "hostQuirkOnly" "toUsers"];
        expected = ["ana: hostOnly" "ana: hostQuirkOnly" "ana: toUsers"];
      };

      testReportsTheMisplacedContent = {
        expr = (check [] ["hostOnly"]).misplaced;
        expected = [
          {
            entity = "ana";
            kind = "user";
            aspect = "hostOnly";
            keys = ["nixos"];
          }
        ];
      };

      # Reported even when the aspect is also included where it belongs.
      testMisplacedDespiteRightPlace = {
        expr = misplaced ["userOnly"] ["userOnly"];
        expected = ["box: userOnly"];
      };

      testEitherKind = let
        either = ["both" "group" "toHosts" "markedBoth"];
      in {
        expr = misplaced either either;
        expected = [];
      };

      testMarkerReplacesGuess = {
        expr = misplaced ["markedUser"] [];
        expected = ["box: markedUser"];
      };

      testUnknownAndSyntheticAspectsAreSkipped = {
        expr = check ["toHosts/to-hosts" "box" "<anon>"] ["toHosts/to-hosts" "den/batteries/unfree"];
        expected = {
          misplaced = [];
          ignored = [];
          withoutHomeManager = [];
        };
      };

      testIgnoredHostHalf = {
        expr = ignored [] ["both" "hostQuirk"];
        expected = ["both: nixos" "hostQuirk: hostData"];
      };

      testNotIgnoredWhenHostIncludesIt = {
        expr = ignored ["both" "hostQuirk"] ["both" "hostQuirk"];
        expected = [];
      };

      # A host without the user half of an aspect is normal.
      testUserHalfOnHostIsFine = {
        expr = ignored ["both"] [];
        expected = [];
      };

      # An empty class still counts as present, since a function's result is unknown.
      testEmptyContentIsPresent = {
        expr = misplaced [] ["toHosts" "emptyHost"];
        expected = ["ana: emptyHost"];
      };

      testWithoutHomeManager = let
        report = usersWithoutHomeManager:
          (amanako.lib.checkEntityKinds {
            included = {
              host.box = ["both"];
              user.ana = ["userOnly" "both" "group/nested" "markedBoth" "markedUser" "accountOnly"];
            };
            inherit usersWithoutHomeManager aspects;
            quirks = [];
            quirkKinds = {};
          })
          .withoutHomeManager
          |> map (r: "${r.entity}: ${r.aspect}");
      in {
        expr = {
          with_ = report [];
          without = report ["ana"];
        };
        expected = {
          with_ = [];
          without = ["ana: userOnly" "ana: both" "ana: group.nested"];
        };
      };

      # `provides.to-hosts` delivers `nixos`, but not quirks.
      testToHosts = {
        expr = ignored [] ["toHosts" "toHostsAndQuirk"];
        expected = ["toHostsAndQuirk: hostData"];
      };

      # A host's settings also cover the aspects its users include.
      testHostSettingsAreNotIgnored = {
        expr = ignored [] ["hostSettingsAndHm"];
        expected = [];
      };

      testMarkerSilencesIgnored = {
        expr = ignored [] ["markedUser" "markedBoth"];
        expected = [];
      };

      testUnlabelledQuirkThrows = {
        expr =
          throws
          (amanako.lib.checkEntityKinds {
            included = {
              host.box = ["hostOnly"];
              user = {};
            };
            inherit aspects;
            quirks = ["newQuirk"];
            quirkKinds = {};
          })
          .misplaced;
        expected = true;
      };

      testLabelledQuirksExist = {
        expr = lib.subtractLists (lib.attrNames den.quirks) (lib.attrNames amanako.quirkKinds);
        expected = [];
      };
    };
  };
}
