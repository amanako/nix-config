# Who `extra.stylix` themes: a host including it themes itself and its Home
# Manager users, a user excluding it (`excludes`) opts out, and a user
# including it as well gets it once.
# Evaluated on a throwaway host in a second evaluation of this flake, like the
# probes, so it never reaches the real outputs.
{
  inputs,
  lib,
  ...
}: let
  host = "stylix-host";

  stylixModule = {den, ...}: {
    den = {
      aspects = {
        ${host}.includes = [
          den.aspects.extra.stylix
          {
            nixos = {
              fileSystems."/" = {
                device = "tmpfs";
                fsType = "tmpfs";
              };
              boot.loader.grub.enable = false;
            };
          }
        ];
        stylix-refuses.excludes = [den.aspects.extra.stylix];
        stylix-self.includes = [den.aspects.extra.stylix];
      };

      hosts.x86_64-linux.${host} = {
        repoRoot = "/probe";
        settings.basic.machine.type = "desktop";
        users = {
          stylix-keeps.isPrimaryUser = true;
          stylix-refuses.isPrimaryUser = false;
          stylix-self.isPrimaryUser = false;
        };
      };
    };
  };

  inherit
    ((inputs.flake-parts.lib.evalFlakeModule {inherit inputs;} {
        imports = [(inputs.import-tree ../.) stylixModule];
      })
      .config
      .flake
      .nixosConfigurations
      .${
        host
      })
    config
    ;

  # What a user's theming comes down to.
  themeOf = user: let
    inherit (config.home-manager.users.${user}) stylix;
  in
    {inherit (stylix) enable;}
    // lib.optionalAttrs stylix.enable {
      scheme = baseNameOf (toString stylix.base16Scheme);
      monospace = stylix.fonts.monospace.name;
      kde = stylix.targets.kde.enable;
    };
in {
  perSystem = {
    pkgs,
    system,
    ...
  }: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;
  in {
    checks = lib.optionalAttrs (system == "x86_64-linux") {
      stylix-opt-out = mkEvalTests "stylix-opt-out" {
        testHostIsThemed = {
          expr = config.stylix.enable;
          expected = true;
        };

        testUserFollowsHost = {
          expr = (themeOf "stylix-keeps").enable;
          expected = true;
        };

        # The host still themes itself.
        testExcludingOptsOut = {
          expr = themeOf "stylix-refuses";
          expected.enable = false;
        };

        # Including it as well as receiving it changes nothing.
        testIncludingItTooIsTheSame = {
          expr = themeOf "stylix-self";
          expected = themeOf "stylix-keeps";
        };
      };
    };
  };
}
