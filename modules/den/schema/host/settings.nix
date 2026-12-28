{
  amanako,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  hostSettings = amanako.lib.mkSettings {
    key = "hostSettings";
    extraKeys.hostSecrets = {host, ...}: amanako.lib.hostSecretOptions host;
  };
in {
  den.reservedKeys = hostSettings.reservedKeys;
  amanako.entityKinds.host.settingsKeys = hostSettings.reservedKeys;

  # A module of the host entity: den passes it no context, so the host is
  # `config`. Settings blocks that are functions get it.
  den.schema.host = {config, ...}: let
    host = config;

    # Only what the host includes itself, and what its users send it with
    # `provides.to-hosts` (`<aspect>/to-hosts`): an aspect a user includes
    # doesn't give the host its settings.
    own = lib.genAttrs (amanako.lib.ownAspects {inherit host;}) (_: true);
    isOwnOrSent = identity: own ? ${identity} || lib.hasSuffix "/to-hosts" identity;

    settings = hostSettings.forEntity {
      context = {inherit host lib;};
      included =
        lib.optionals (config ? resolved) config.aspects
        |> lib.filter (node: isOwnOrSent (node.identity or ""));
    };
  in {
    options.settings = settings.option;

    # Read by `security.host-secrets-collector`.
    options.secrets =
      mkOption {
        type = types.listOf (types.submodule {
          options = {
            aspect = mkOption {
              type = types.listOf types.str;
              description = "Attrpath of the aspect needing the secret.";
            };

            setting = mkOption {
              type = types.str;
              description = "Name of the secret in the aspect's `hostSecrets`, and of its setting.";
            };

            name = mkOption {
              type = types.str;
              example = "harmonia-key";
              description = "Name of the sops secret, and its key in a `defaultSopsFile`.";
            };

            file = mkOption {
              type = types.str;
              example = "harmonia.yaml";
              description = "File holding the secret, in the host's `secretsDir`.";
            };

            key = mkOption {
              type = types.nullOr types.str;
              default = null;
              example = "key";
              description = "Key of the secret inside the file. Null uses `name`.";
            };

            format = mkOption {
              type = types.nullOr types.str;
              default = null;
              example = "binary";
              description = "Format of the file, when it isn't sops-nix's default.";
            };

            owner = mkOption {
              type = types.nullOr types.str;
              default = null;
              example = "grafana";
              description = "User owning the decrypted file. Null leaves it to root.";
            };

            restartUnits = mkOption {
              type = types.listOf types.str;
              default = [];
              example = ["pihole-ftl.service"];
              description = "Units to restart when the secret changes in sops.";
            };

            description = mkOption {
              type = types.str;
              description = "What the secret is, used in the descriptions of its settings.";
            };

            nixos = mkOption {
              type = types.functionTo types.raw;
              example = lib.literalExpression "{path, ...}: {services.harmonia.cache.signKeyPaths = [path];}";
              description = "NixOS configuration using the secret, given `path` (the file at runtime) and `host`.";
            };
          };
        });
        default =
          settings.declarationsOf "hostSecrets"
          |> lib.concatMap ({
            aspect,
            value,
          }:
            value |> lib.mapAttrsToList (setting: secret: secret // {inherit aspect setting;}));
        readOnly = true;
        internal = true;
        description = "Secrets the host's aspects need, from their `hostSecrets`.";
      }
      // {
        identity = false;
      };
  };
}
