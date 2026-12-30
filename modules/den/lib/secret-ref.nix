# Typed references to secrets, so an aspect needing one doesn't dictate where it
# is kept, nor that sops provides it.
#
# - `amanako.lib.hostSecretOptions`: the settings generated for an aspect's
#   `hostSecrets` (modules/den/schema/host/settings.nix). Hosts opt in to sops by
#   including `security.sops`; until then they see only a `<secret>File`
#   setting, for a file they provide themselves.
# - `amanako.lib.mkSecretOption`: one sops reference, for a user's secret
#   (`utilities.anki.web-sync`) or an aspect whose purpose is wiring a sops
#   secret (`security.tailscale.authkey-sops`).
# - `amanako.lib.toSopsSecret`: turns a reference into a `sops.secrets.<name>`
#   declaration. Add `owner`, `mode`, ... with `//`.
{
  config,
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  inherit
    (config.amanako.lib)
    includesAspect
    mkSecretOption
    ;
in {
  amanako.lib = {
    # The default location is `file` in the entity's secrets directory, one file
    # per service. An entity with a `defaultSopsFile` keeps all secrets there
    # instead, each under its own name.
    mkSecretOption = {
      # What the secret is. `just secret` shows it next to the key to fill in.
      description,
      # Added to the setting's own description only.
      note ? "",
      # The entity's `security.sops` settings.
      sops,
      file,
      key ? null,
      format ? null,
    }: let
      single = sops.defaultSopsFile != null;
    in
      mkOption {
        type = types.submodule {
          options = {
            sopsFile = mkOption {
              type = types.path;
              default =
                if single
                then sops.defaultSopsFile
                else sops.secretsDir + "/${file}";
              defaultText = "`defaultSopsFile` if set, else `${file}` in `secretsDir`";
              description = "Encrypted file holding the secret.";
            };

            key = mkOption {
              type = types.nullOr types.str;
              default =
                if single
                then null
                else key;
              example = "grafana/password";
              description = ''
                Key of the secret inside `sopsFile`; `/` separates nested keys.
                Null leaves sops-nix's default, the name of the secret.
              '';
            };

            format = mkOption {
              type = types.nullOr (types.enum ["yaml" "json" "ini" "dotenv" "binary"]);
              default =
                if single
                then null
                else format;
              example = "binary";
              description = ''
                Format of `sopsFile`; `binary` makes the whole file the secret.
                Null leaves sops-nix's default format.
              '';
            };

            description = mkOption {
              type = types.str;
              default = lib.trim description;
              internal = true;
              description = "What the secret is, for `sops.secrets.<name>.description`.";
            };
          };
        };
        default = {};
        description = lib.trim "${lib.trim description} ${note}";
      };

    toSopsSecret = secret:
      {
        inherit
          (secret)
          sopsFile
          key
          format
          description
          ;
      }
      |> lib.filterAttrs (_: value: value != null);

    hostSecretOptions = host:
      lib.concatMapAttrs (setting: secret:
        {
          "${setting}File" = mkOption {
            type = types.nullOr (types.strMatching "/.*");
            default = null;
            example = "/var/lib/secrets/${secret.name}";
            description = ''
              ${secret.description} Path of a file on the host holding it, which
              you provide yourself. Leave null to use sops, by including
              `security.sops`.
            '';
          };
        }
        // lib.optionalAttrs (includesAspect {inherit host;} den.aspects.security.sops) {
          ${setting} = mkSecretOption ({
              sops = host.settings.security.sops;
              inherit (secret) file description;
              note = "Unused when `${setting}File` is set.";
            }
            // lib.intersectAttrs {
              key = null;
              format = null;
            }
            secret);
        });
  };
}
