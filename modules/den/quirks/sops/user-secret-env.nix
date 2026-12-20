{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.userSecretEnv = "user";

  den.quirks.userSecretEnv = {
    description = ''
      User secrets exposed as environment variables, keyed by variable name.
      `security.sops-user` decrypts them and hands each to the systemd user
      services it names, so those services need no knowledge of sops. Without
      `security.sops-user` contributions are unused.

      Contributions naming the same variable are merged with
      `amanako.lib.strictMerge`: `services` are concatenated and the rest must
      agree, or a Home Manager assertion fails.
    '';

    type = types.attrsOf (types.submodule ({name, ...}: {
      options = {
        secret = mkOption {
          # Also the name of its file, so keep to one spelling.
          type = types.strMatching "[a-z0-9]+(-[a-z0-9]+)*";
          default = name |> lib.toLower |> lib.replaceStrings ["_"] ["-"];
          defaultText = "the variable in kebab-case, e.g. `openrouter-api-key`";
          example = "openrouter-api-key";
          description = "Name of the sops secret holding the value, in kebab-case.";
        };

        sopsFile = mkOption {
          type = types.nullOr types.path;
          default = null;
          description = ''
            Encrypted file holding the secret. Null uses the user's
            `security.sops-user.defaultSopsFile` if set, else `<secret>.yaml` in
            their `secretsDir`.
          '';
        };

        key = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "openrouter/key";
          description = "Key of the secret inside the file. Null uses the name of the secret.";
        };

        services = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["vixd"];
          description = "Systemd user services started with this variable set.";
        };
      };
    }));
  };
}
