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
      anyHost = {
        nixos = {};
        darwin = {};
      };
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
      part = {
        partOf.meta.name = "den.aspects.group";
        entityKinds = ["host" "user"];
      };
      namespacedPart = {
        partOf.meta.name = "den.ful.space.entry";
        hm = {};
      };
      # Includes as den stores them: aspect values carry their path.
      wrapper.includes = [
        {meta.name = "den.aspects.userOnly";}
        {__aspectChain = ["group" "nested"];}
        ({host, ...}: {})
      ];
    };

    entityKinds = {
      host = {
        classes = ["nixos" "darwin"];
        receives = _: [];
        sharedClasses = [];
        settingsKeys = ["hostSettings"];
      };
      user = {
        classes = ["hm"];
        receives = _: [];
        sharedClasses = ["user"];
        settingsKeys = ["userSettings"];
      };
    };

    checkWith = {
      host ? [],
      user ? [],
      hostReceives ? ["nixos"],
      userReceives ? ["hm"],
      ...
    } @ args: let
      box = {
        name = "box";
        kind = "host";
        includes = host;
        receives = hostReceives;
      };
    in
      amanako.lib.checkEntityKinds ({
          entities = [
            box
            {
              name = "ana";
              kind = "user";
              includes = user;
              receives = userReceives;
              parent = box;
            }
          ];
          inherit aspects entityKinds;
          quirks = ["hostData" "userData"];
          inferred = {
            hostData = ["host"];
            userData = ["user"];
          };
          overrides = {};
        }
        // removeAttrs args ["host" "user" "hostReceives" "userReceives"]);

    check = host: user: checkWith {inherit host user;};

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
            parent = "box";
            aspect = "hostOnly";
            keys = ["nixos"];
            through = [];
            kinds = ["host" "user"];
          }
        ];
      };

      testPartWithoutItsAspect = {
        expr = (check [] ["part" "namespacedPart"]).orphaned;
        expected =
          [
            {
              aspect = "part";
              partOf = "group";
            }
            {
              aspect = "namespacedPart";
              partOf = "space.entry";
            }
          ]
          |> map (report:
            report
            // {
              entity = "ana";
              kind = "user";
              parent = "box";
              through = [];
            });
      };

      testPartWithItsAspect = {
        expr = (check ["group" "part"] ["namespacedPart" "space/entry"]).orphaned;
        expected = [];
      };

      # A host delivers parts to its users with `provides.to-users`.
      testPartFromTheHost = {
        expr = (check ["group"] ["part"]).orphaned;
        expected = [];
      };

      # What a user includes never configures its host.
      testPartOfAnAspectOnlyUsersInclude = {
        expr = (check ["part"] ["group"]).orphaned |> map (report: report.entity);
        expected = ["box"];
      };

      # Which of the entity's aspects brought it in, top-level or nested.
      testThrough = {
        expr =
          (check ["wrapper" "userOnly" "group/nested"] []).misplaced
          |> map (r: "${r.aspect} through ${toString r.through}");
        expected = ["userOnly through wrapper" "group.nested through wrapper"];
      };

      # Kinds that accept the inclusion: the marker's or the guess, plus the entity's.
      testSuggestedKinds = {
        expr =
          ((check ["markedUser" "userOnly"] []).misplaced ++ (check [] ["both"]).ignored)
          |> map (r: "${r.aspect}: ${toString r.kinds}");
        expected = ["markedUser: host user" "userOnly: host user" "both: host user"];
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
          orphaned = [];
          unreceived = [];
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

      testUserWithoutHomeManager = let
        report = userReceives:
          (checkWith {
            host = ["both"];
            user = ["userOnly" "both" "group/nested" "markedBoth" "markedUser" "accountOnly"];
            inherit userReceives;
          })
          .unreceived
          |> map (r: "${r.entity}: ${r.aspect}");
      in {
        expr = {
          with_ = report ["hm"];
          without = report [];
        };
        expected = {
          with_ = [];
          without = ["ana: userOnly" "ana: both" "ana: group.nested"];
        };
      };

      testHostOfAnotherClass = {
        expr =
          (checkWith {
            host = ["hostOnly" "anyHost" "hostQuirkOnly"];
            hostReceives = ["darwin"];
          })
          .unreceived
          |> map (r: "${r.entity}: ${r.aspect}: ${toString r.keys}");
        expected = ["box: hostOnly: nixos"];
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

      testUnreadQuirkThrows = {
        expr =
          throws
          (checkWith {
            host = ["hostOnly"];
            quirks = ["newQuirk"];
          })
          .misplaced;
        expected = true;
      };

      testOverrideReplacesInferredKind = {
        expr =
          (checkWith {
            user = ["hostQuirkOnly"];
            overrides.hostData = ["user"];
          })
          .misplaced;
        expected = [];
      };

      # Says nothing about who the aspect is meant for.
      testQuirkOfSeveralKinds = {
        expr =
          (checkWith {
            host = ["hostQuirkOnly"];
            user = ["hostQuirkOnly"];
            inferred = {
              hostData = ["host" "user"];
              userData = ["user"];
            };
          })
          .misplaced;
        expected = [];
      };

      testInferQuirkKinds = {
        expr = amanako.lib.inferQuirkKinds {
          inherit entityKinds;
          quirks = ["hostData" "userData" "shared" "unread" "provided"];
          aspects = {
            # As den stores class content.
            collector.nixos.__contentValues = [{value = {hostData, ...}: hostData;}];
            group.nested.hm = {
              userData,
              shared ? [],
              ...
            }:
              userData ++ shared;
            other.darwin = {
              shared,
              pkgs,
            }:
              shared;
            static.nixos.__contentValues = [{value = {};}];
            emitter.unread = [];
            deliverer.provides.to-hosts.nixos = {provided, ...}: provided;
          };
        };
        expected = {
          hostData = ["host"];
          userData = ["user"];
          shared = ["host" "user"];
        };
      };

      testOverriddenQuirksExist = {
        expr = lib.subtractLists (lib.attrNames den.quirks) (lib.attrNames amanako.quirkKinds);
        expected = [];
      };
    };
  };
}
