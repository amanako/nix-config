# The `userSecretEnv` collector of `security.sops`, its second `hm`: declares the
# secrets, renders all variables into `secrets.env` (to `source` in a shell)
# and, for each named service, only its own variables into `<service>.env`,
# which the service loads once sops-nix has decrypted it.
{amanako, ...}: {
  den.aspects.security.sops = {
    hm = {
      userSecretEnv,
      user,
      config,
      lib,
      ...
    }: let
      cfg = user.settings.security.sops;

      merged = userSecretEnv |> amanako.lib.strictMerge {name = "userSecretEnv";};
      variables = merged.value;

      services =
        variables
        |> lib.attrValues
        |> lib.concatMap (variable: variable.services)
        |> lib.unique;

      # The cleartext replaces the placeholders at activation, in the runtime
      # directory, so it never enters the Nix store.
      mkEnvFile = selected: {
        content =
          selected
          |> lib.mapAttrsToList (name: variable: ''
            ${name}="${config.sops.placeholder.${variable.secret}}"
          '')
          |> lib.concatStrings;
        mode = "0400";
      };

      variablesOf = service: variables |> lib.filterAttrs (_: variable: lib.elem service variable.services);
    in {
      sops = {
        secrets =
          variables
          |> lib.mapAttrs' (name: variable:
            lib.nameValuePair variable.secret (amanako.lib.toSopsSecret {
              inherit (variable) key;
              format = null;
              description = "Value of the environment variable `${name}`.";
              sopsFile =
                if variable.sopsFile != null
                then variable.sopsFile
                else if cfg.defaultSopsFile != null
                then cfg.defaultSopsFile
                else cfg.secretsDir + "/${variable.secret}.yaml";
            }));

        templates =
          lib.optionalAttrs (variables != {}) {"secrets.env" = mkEnvFile variables;}
          // (services
            |> map (service: lib.nameValuePair "${service}.env" (mkEnvFile (variablesOf service)))
            |> lib.listToAttrs);
      };

      systemd.user.services = lib.genAttrs services (service: {
        Unit = {
          Requires = ["sops-nix.service"];
          After = ["sops-nix.service"];
        };
        Service.EnvironmentFile = config.sops.templates."${service}.env".path;
      });

      assertions =
        merged.assertions
        ++ (services
          |> map (service: {
            # Attaching the file to a service nothing defines would create an
            # empty unit instead.
            assertion = config.systemd.user.services.${service}.Service ? ExecStart;
            message = ''
              userSecretEnv: ${variablesOf service |> lib.attrNames |> lib.concatStringsSep ", "} is meant for the user service `${service}`, which nothing defines.
              Include the aspect that defines it, or remove it from `services`.
            '';
          }));
    };
  };
}
