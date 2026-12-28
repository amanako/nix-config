{amanako, ...}: {
  den.aspects.security.host-secrets-collector = {
    description = ''
      Provides the secrets aspects declare in `hostSecrets`: from sops on hosts
      including `security.sops`, otherwise from the files named in the
      `<secret>File` settings. Fails with both ways out when neither applies.
    '';

    nixos = {
      host,
      config,
      lib,
      ...
    }: let
      provide = secret: let
        cfg = lib.getAttrFromPath secret.aspect host.settings;
        ownFile = cfg."${secret.setting}File";
        # The setting exists only on hosts including `security.sops`.
        fromSops = ownFile == null && cfg ? ${secret.setting};
        aspect = lib.concatStringsSep "." secret.aspect;

        path =
          if fromSops
          then config.sops.secrets.${secret.name}.path
          else if ownFile != null
          then ownFile
          # Never built: lets evaluation reach the assertion below.
          else "/missing-secret/${secret.name}";
      in
        [
          (secret.nixos {inherit path host;})
          {
            assertions = [
              {
                assertion = ownFile != null || fromSops;
                message = ''
                  ${aspect}: host ${host.name} needs the secret `${secret.setting}`. Either
                  - include `den.aspects.security.sops` to keep it encrypted in this repository, or
                  - set `settings.${aspect}.${secret.setting}File` to a file on the host holding it.
                '';
              }
            ];
          }
        ]
        # Without `security.sops` the `sops` option doesn't exist.
        ++ lib.optional fromSops {
          sops.secrets.${secret.name} =
            amanako.lib.toSopsSecret cfg.${secret.setting}
            // lib.optionalAttrs (secret.owner != null) {inherit (secret) owner;}
            // lib.optionalAttrs (secret.restartUnits != []) {inherit (secret) restartUnits;};
        };
    in {
      imports = host.secrets |> lib.concatMap provide;
    };
  };
}
