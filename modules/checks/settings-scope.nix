# Which entity gets an aspect's settings: the host only the `hostSettings` of
# aspects it includes or its users send it (`provides.to-hosts`), a user only the
# `userSettings` of aspects it includes or its host sends it (`provides.to-users`). Also tests `amanako.lib.includesAspect`,
# which answers from the same includes.
# Evaluated on a throwaway host in a second evaluation of this flake, like the
# probes, so it never reaches the real outputs.
{
  amanako,
  inputs,
  lib,
  ...
}: let
  option = default:
    lib.mkOption {
      type = lib.types.str;
      inherit default;
    };

  # Settings on both sides, so either entity could pick them up.
  both = {
    hostSettings.h = option "host";
    userSettings.u = option "user";
  };

  scopeModule = {den, ...}: {
    den = {
      aspects = {
        scope-on-host = both;
        scope-on-user = both;
        scope-to-hosts.provides.to-hosts.hostSettings.h = option "sent to the host";
        scope-to-users.provides.to-users.userSettings.u = option "sent to the user";
        # Settings blocks that are functions get the entity's host too.
        scope-host-name.userSettings = {host, ...}: {name = option host.name;};

        scope-host.includes = [den.aspects.scope-on-host den.aspects.scope-to-users];
        scope-user.includes = [den.aspects.scope-on-user den.aspects.scope-to-hosts den.aspects.scope-host-name];
      };

      hosts.x86_64-linux.scope-host = {
        repoRoot = "/probe";
        users.scope-user.isPrimaryUser = true;
      };
    };
  };

  inherit
    ((inputs.flake-parts.lib.evalFlakeModule {inherit inputs;} {
        imports = [(inputs.import-tree ../.) scopeModule];
      })
      .config)
    den
    ;

  scoped = den.hosts.x86_64-linux.scope-host;

  # The settings of the test aspects only.
  ofScope = settings: settings |> lib.filterAttrs (name: _: lib.hasPrefix "scope-" name);
in {
  perSystem = {
    pkgs,
    system,
    ...
  }: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;
  in {
    checks = lib.optionalAttrs (system == "x86_64-linux") {
      settings-scope = mkEvalTests "settings-scope" {
        testHost = {
          expr = ofScope scoped.settings;
          expected = {
            scope-on-host.h = "host";
            scope-to-hosts.to-hosts.h = "sent to the host";
          };
        };

        testUser = {
          expr = ofScope scoped.users.scope-user.settings;
          expected = {
            scope-on-user.u = "user";
            scope-to-users.to-users.u = "sent to the user";
            scope-host-name.name = "scope-host";
          };
        };

        testIncludesAspect = {
          expr = let
            includes = amanako.lib.includesAspect;
            user = scoped.users.scope-user;
          in {
            hostOwn = includes {host = scoped;} den.aspects.scope-on-host;
            hostFromUser = includes {host = scoped;} den.aspects.scope-on-user;
            userOwn =
              includes {
                host = scoped;
                entity = user;
              }
              den.aspects.scope-on-user;
            # Not supported yet: throws instead of answering false.
            namespace = (builtins.tryEval (includes {host = scoped;} den.ful.niri.full)).success;
          };
          expected = {
            hostOwn = true;
            hostFromUser = false;
            userOwn = true;
            namespace = false;
          };
        };
      };
    };
  };
}
