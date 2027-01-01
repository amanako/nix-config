# Tests for `dev.shells`, which every user has: it includes the fallback shell
# only for users without any other shell, no matter in which order or through
# what they include theirs.
# Evaluated on a throwaway host in a second evaluation of this flake, like the
# probes, so it never reaches the real outputs.
{
  inputs,
  lib,
  ...
}: let
  shellsModule = {den, ...}: let
    inherit (den.aspects.dev) shells;
  in {
    den = {
      aspects = {
        shells-group.includes = [shells.fish];

        shells-none.includes = [];
        shells-only-fish.includes = [shells.fish];
        shells-parent-first.includes = [shells shells.fish];
        shells-parent-last.includes = [shells.fish shells];
        shells-nested.includes = [shells den.aspects.shells-group];
        shells-both.includes = [shells shells.nushell shells.bash];
      };

      hosts.x86_64-linux.shells-host = {
        repoRoot = "/probe";
        users =
          ["none" "only-fish" "parent-first" "parent-last" "nested" "both"]
          |> map (name: lib.nameValuePair "shells-${name}" {isPrimaryUser = false;})
          |> lib.listToAttrs;
      };
    };
  };

  inherit
    ((inputs.flake-parts.lib.evalFlakeModule {inherit inputs;} {
        imports = [(inputs.import-tree ../.) shellsModule];
      })
      .config)
    den
    ;

  activeShells =
    den.hosts.x86_64-linux.shells-host.users
    |> lib.mapAttrs (_: user: user.settings.dev.shells.activeShells);
in {
  perSystem = {
    pkgs,
    system,
    ...
  }: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;
  in {
    checks = lib.optionalAttrs (system == "x86_64-linux") {
      shells = mkEvalTests "shells" {
        testFallbackWithoutShell = {
          expr = lib.length activeShells.shells-none;
          expected = 1;
        };

        testNoFallbackNextToOtherShells = {
          expr = removeAttrs activeShells ["shells-none"];
          expected = {
            shells-only-fish = ["fish"];
            shells-parent-first = ["fish"];
            shells-parent-last = ["fish"];
            shells-nested = ["fish"];
            shells-both = ["bash" "nushell"];
          };
        };
      };
    };
  };
}
