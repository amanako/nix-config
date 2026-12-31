# Tests for `amanako.lib.mkSettings` (modules/den/lib/mk-settings.nix): which
# aspects get settings, and that names that would silently lose them fail.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    option = default:
      lib.mkOption {
        type = lib.types.str;
        inherit default;
      };

    # Every aspect whose attrpath is in `included` counts as included.
    settingsOf = {
      aspects ? {},
      namespaces ? {},
      included,
      extraKeys ? {},
      values ? {},
    }: let
      generator = amanako.lib.mkSettings {
        inherit aspects namespaces extraKeys;
        key = "hostSettings";
        contentKeys = {
          nixos = {};
          quirk = {};
        };
      };
      settings = generator.forEntity {
        context = {host.name = "probe";};
        included = included |> map (identity: {inherit identity;});
      };
    in {
      inherit (generator) reservedKeys;
      inherit (settings) declarationsOf;
      inherit (lib.evalModules {
        modules = [
          {
            options.settings = settings.option;
            config.settings = values;
          }
        ];
      }) config;
    };

    valuesOf = args: (settingsOf args).config.settings;
  in {
    checks.mk-settings = mkEvalTests "mk-settings" {
      testMirrorsIncludedAspects = {
        expr = valuesOf {
          aspects.group = {
            hostSettings.unused = option "group isn't included";
            used.hostSettings.size = option "1G";
            unused.hostSettings.size = option "2G";
          };
          included = ["group/used"];
        };
        # A parent on the way to an included aspect keeps its own settings.
        expected.group = {
          unused = "group isn't included";
          used.size = "1G";
        };
      };

      testNothingIncluded = {
        expr = valuesOf {
          aspects.a.hostSettings.x = option "x";
          included = [];
        };
        expected = {};
      };

      testFunctionReceivesContext = {
        expr = valuesOf {
          aspects.a.hostSettings = {host, ...}: {name = option host.name;};
          included = ["a"];
        };
        expected.a.name = "probe";
      };

      # At the root, a class or quirk name can only be an aspect's.
      testRootAspectNamedLikeAQuirk = {
        expr = valuesOf {
          aspects.quirk.hostSettings.x = option "x";
          included = ["quirk"];
        };
        expected.quirk.x = "x";
      };

      testNamespaceAspectNamedLikeAQuirk = {
        expr = valuesOf {
          namespaces.space.quirk.hostSettings.x = option "x";
          included = ["space/quirk"];
        };
        expected.space.quirk.x = "x";
      };

      testClassContentIsNotAnAspect = {
        expr = valuesOf {
          aspects.a = {
            hostSettings.x = option "x";
            nixos.services.y = {};
          };
          included = ["a"];
        };
        expected.a.x = "x";
      };

      testNestedAspectNamedLikeAQuirkThrows = {
        expr = throws (valuesOf {
          aspects.a.quirk.hostSettings.x = option "x";
          included = ["a"];
        });
        expected = true;
      };

      testSettingNamedLikeASubAspectThrows = {
        expr = throws (valuesOf {
          aspects.a = {
            hostSettings.b = option "own";
            b.hostSettings.x = option "x";
          };
          included = ["a" "a/b"];
        });
        expected = true;
      };

      # Pair with the passing cases above: the messages can't be read here.
      testSettingOfAnAspectNotIncludedThrows = {
        expr = throws (valuesOf {
          aspects.group = {
            used.hostSettings.size = option "1G";
            unused.hostSettings.size = option "2G";
          };
          included = ["group/used"];
          values.group.unused.size = "3G";
        });
        expected = true;
      };

      testUnknownSettingThrows = {
        expr = throws (valuesOf {
          aspects.a.hostSettings.x = option "x";
          included = ["a"];
          values.a.y = "y";
        });
        expected = true;
      };

      testValues = {
        expr = valuesOf {
          aspects.a = {
            hostSettings.x = option "x";
            b.hostSettings.y = option "y";
          };
          included = ["a/b"];
          values.a = {
            x = "1";
            b.y = "2";
          };
        };
        expected.a = {
          x = "1";
          b.y = "2";
        };
      };

      testExtraKeys = {
        expr = let
          settings = settingsOf {
            aspects.a.b.hostSecrets.key = "from sops";
            extraKeys.hostSecrets = _: lib.mapAttrs (_: option);
            included = ["a/b"];
          };
        in {
          inherit (settings) reservedKeys;
          inherit (settings.config.settings.a) b;
          declarations = settings.declarationsOf "hostSecrets";
        };
        expected = {
          reservedKeys = ["hostSettings" "hostSecrets"];
          b.key = "from sops";
          declarations = [
            {
              aspect = ["a" "b"];
              value.key = "from sops";
            }
          ];
        };
      };
    };
  };
}
