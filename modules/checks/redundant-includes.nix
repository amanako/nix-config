# Tests for `amanako.lib.redundantIncludes` (modules/den/lib/redundant-includes.nix):
# which includes are reported, on made-up aspects.
{
  amanako,
  den,
  lib,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    # Includes as den stores them: aspect values carry their path, and a group
    # is a function returning its name and members.
    aspect = path: {__aspectChain = lib.splitString "." path;};
    group = path: members: {
      __functor = _self: _args: {
        name = "${path}._";
        includes = members |> map aspect;
      };
    };

    tree = {
      editor = {
        cpp = {
          includes = [(aspect "editor")];
          debugger.includes = [(aspect "editor.cpp")];
        };
        # Works without the editor.
        toolchain = {};
        android.includes = [(aspect "editor.toolchain")];
        plugins.yank.includes = [(aspect "editor.cpp")];
        all.includes = [(aspect "editor.cpp")];
        light = {
          includes = [(aspect "editor.cpp")];
          excludes = [(aspect "editor")];
        };
      };
      space = {
        entry = {};
        theme.includes = [(aspect "space.entry")];
        standalone = {};
      };
      group = {
        entry = {};
        other.includes = [(aspect "group.entry")];
        nested = {
          entry = {};
          other.includes = [(aspect "group.nested.entry")];
        };
      };
      top.includes = [(aspect "group.other")];
      circle = {
        includes = [(aspect "circle.part")];
        part.includes = [(aspect "circle")];
      };
    };

    # `below` are aspects of the entity's own, e.g. `ana.hardware`.
    redundant = includes: redundantWith {inherit includes;};
    redundantWith = {
      includes,
      below ? {},
      included ? lib.attrNames below |> map (name: "ana/${name}"),
      excludes ? [],
      entry ? {},
      onHost ? null,
    }:
      amanako.lib.redundantIncludes {
        roots = ["ana"] ++ lib.optional (onHost != null) "ana@box";
        inherit included entry;
        aspects = tree // {"ana@box".includes = onHost;} // {ana = {inherit includes excludes;} // (below |> lib.mapAttrs (_: includes: {inherit includes;}));};
      }
      |> map ({
        aspect,
        count,
        through,
      }: "${aspect} ${toString count} ${toString through}");
  in {
    checks.redundant-includes = mkEvalTests "redundant-includes" {
      testParent = {
        expr = redundant [(aspect "editor") (aspect "editor.cpp")];
        expected = ["editor 1 editor.cpp"];
      };

      testParentsOfParents = {
        expr = redundant [(aspect "editor") (aspect "editor.cpp") (aspect "editor.cpp.debugger")];
        expected = ["editor 1 editor.cpp editor.cpp.debugger" "editor.cpp 1 editor.cpp.debugger"];
      };

      # The parent isn't brought along, whatever the path looks like.
      testParentNotIncluded = {
        expr = redundant [(aspect "editor") (aspect "editor.toolchain")];
        expected = [];
      };

      # True, but nothing tells from the path.
      testSiblingAndUnrelated = {
        expr = redundant [(aspect "editor.toolchain") (aspect "editor.android") (aspect "editor.cpp") (aspect "editor.plugins.yank") (aspect "group.other") (aspect "top")];
        expected = [];
      };

      testNamespaceEntry = {
        expr = redundant [(aspect "space.entry") (aspect "space.theme")];
        expected = ["space.entry 1 space.theme"];
      };

      testNamespaceEntryNotIncluded = {
        expr = redundant [(aspect "space.entry") (aspect "space.standalone")];
        expected = [];
      };

      # Only the top level of a namespace has an `entry`.
      testNestedAspectNamedEntry = {
        expr = redundant [(aspect "group.nested.entry") (aspect "group.nested.other")];
        expected = [];
      };

      testDuplicate = {
        expr = redundant [(aspect "editor") (aspect "editor")];
        expected = ["editor 2 "];
      };

      testGroupMember = {
        expr = redundant [(group "editor" ["editor.toolchain" "editor.android"]) (aspect "editor.toolchain")];
        expected = ["editor.toolchain 1 editor._"];
      };

      # A group made by den, as the ones above only imitate it: fails when den
      # changes how it builds `._`, which would otherwise hide repeats.
      testRealGroup = {
        expr = amanako.lib.redundantIncludes {
          roots = ["ana"];
          aspects = den.aspects // {ana.includes = [den.aspects.dev.tools._ den.aspects.dev.tools.git];};
        };
        expected = [
          {
            aspect = "dev.tools.git";
            count = 1;
            through = ["dev.tools._"];
          }
        ];
      };

      # Den builds the group of a namespace in another way.
      testRealNamespaceGroup = {
        expr =
          amanako.lib.redundantIncludes {
            roots = ["ana"];
            aspects = den.aspects // den.ful // {ana.includes = [den.ful.niri._ den.ful.niri.binds];};
          }
          |> map (report: "${report.aspect} ${toString report.through}");
        expected = ["niri.binds niri._"];
      };

      testInlineAspect = {
        expr = redundant [{includes = [(aspect "editor")];} (aspect "editor.cpp")];
        expected = ["editor 1 editor.cpp"];
      };

      testParentThroughGroup = {
        expr = redundant [(group "editor" ["editor.cpp"]) (aspect "editor")];
        expected = ["editor 1 editor._"];
      };

      testGroupAlone = {
        expr = redundant [(group "editor" ["editor.cpp" "editor.toolchain"])];
        expected = [];
      };

      testCircle = {
        expr = redundant [(aspect "circle") (aspect "circle.part")];
        expected = ["circle 1 circle.part"];
      };

      testAcrossOwnAspects = {
        expr = redundantWith {
          includes = [(group "ana" ["ana.work"]) (aspect "editor")];
          below.work = [(aspect "editor.cpp")];
        };
        expected = ["editor 1 editor.cpp"];
      };

      testThroughAnother = {
        expr = redundant [(aspect "editor") (aspect "editor.all")];
        expected = ["editor 1 editor.all"];
      };

      # `editor.all` still comes, but no longer brings `editor`.
      testExcludedOnTheWay = {
        expr = redundantWith {
          includes = [(aspect "editor") (aspect "editor.all")];
          excludes = [(aspect "editor.cpp")];
        };
        expected = [];
      };

      testExcludedInTheEntry = {
        expr = redundantWith {
          includes = [(aspect "editor") (aspect "editor.all")];
          entry.excludes = [(aspect "editor.cpp")];
        };
        expected = [];
      };

      testExcludedByTheOther = {
        expr = redundant [(aspect "editor") (aspect "editor.light")];
        expected = [];
      };

      testExcludedGroupMember = {
        expr = redundantWith {
          includes = [(group "editor" ["editor.toolchain"]) (aspect "editor.toolchain")];
          excludes = [(aspect "editor.toolchain")];
        };
        expected = [];
      };

      # `den.hosts.<system>.<host>.users.ana.includes`.
      testAcrossEntry = {
        expr = redundantWith {
          includes = [(aspect "editor")];
          entry.includes = [(aspect "editor.cpp")];
        };
        expected = ["editor 1 editor.cpp"];
      };

      testAcrossHostQualified = {
        expr = redundantWith {
          includes = [(aspect "editor")];
          onHost = [(aspect "editor.cpp")];
        };
        expected = ["editor 1 editor.cpp"];
      };

      # Den combines `ana` and `ana@box` like this. Real aspects stand for them:
      # the second one lists `dev.editors.vscodium`.
      testOfCombinedAspects = {
        expr = let
          inherit (den.aspects.dev) editors;
        in
          amanako.lib.redundantIncludesOf {
            aspect = {
              name = "<aspects:ana@box+ana>";
              includes = [editors.helix editors.vscodium.cpp];
            };
            includes = [editors.vscodium.cpp];
          } []
          |> map (report: report.aspect);
        expected = ["dev.editors.vscodium"];
      };

      testOwnAspectNotIncluded = {
        expr = redundantWith {
          includes = [(aspect "editor")];
          below.work = [(aspect "editor.cpp")];
          included = [];
        };
        expected = [];
      };

      testInlineIncludes = {
        expr = redundant [({host, ...}: {}) {nixos = {};} {__functor = _: {user, ...}: {};} (aspect "editor")];
        expected = [];
      };
    };
  };
}
