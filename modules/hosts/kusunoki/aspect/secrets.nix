{amanako, ...}: {
  den.aspects.kusunoki.secrets = {
    # Showcase usage of hashed password for users.
    # Every user of the host with a key in the host's `user-passwords.yaml` logs in
    # with that hashed password, so adding or removing one only edits the file.
    # Reference: https://github.com/Mic92/sops-nix#setting-a-users-password.
    nixos = {
      host,
      config,
      lib,
      ...
    }: let
      file = host.settings.security.sops-host.secretsDir + "/user-passwords.yaml";
      keys = amanako.lib.sopsYamlKeys file;
      userNames = host.users |> lib.attrValues |> map (user: user.userName);
      withPassword = lib.intersectLists userNames keys;
    in {
      warnings =
        lib.subtractLists userNames keys
        |> map (name: ''
          kusunoki.secrets: user-passwords.yaml has a password for `${name}`, who isn't a user of the host ${host.name}.
          Remove it with `just secret assets/hosts/${host.name}/secrets/user-passwords.yaml`.
        '');

      sops.secrets =
        withPassword
        |> map (name:
          lib.nameValuePair "${name}-hashed-password" {
            neededForUsers = true;
            key = name;
            sopsFile = file;
          })
        |> lib.listToAttrs;

      users.users = lib.genAttrs withPassword (name: {
        hashedPasswordFile = config.sops-host.secrets."${name}-hashed-password".path;
      });
    };
  };
}
