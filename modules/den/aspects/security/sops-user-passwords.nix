{
  amanako,
  den,
  ...
}: {
  den.aspects.security.sops.user-passwords = {
    description = ''
      Login passwords from sops: every user of the host with a key in the host's
      `user-passwords.yaml` logs in with the hashed password stored there, so
      adding or removing one only edits the file. Users without a key are left
      alone. The host decrypts them at boot, so users don't need sops themselves.
      See https://github.com/Mic92/sops-nix#setting-a-users-password.
    '';

    includes = [
      den.aspects.security.sops
    ];

    nixos = {
      host,
      config,
      lib,
      ...
    }: let
      file = host.settings.security.sops.secretsDir + "/user-passwords.yaml";
      keys = amanako.lib.sopsYamlKeys file;
      userNames = host.users |> lib.attrValues |> map (user: user.userName);
      withPassword = lib.intersectLists userNames keys;
    in {
      warnings =
        lib.subtractLists userNames keys
        |> map (name: ''
          security.sops.user-passwords: user-passwords.yaml has a password for `${name}`, who isn't a user of the host ${host.name}.
          Remove it with `just secret assets/hosts/${host.name}/secrets/user-passwords.yaml`.
        '');

      sops.secrets =
        withPassword
        |> map (name:
          lib.nameValuePair "${name}-hashed-password" {
            neededForUsers = true;
            key = name;
            sopsFile = file;
            description = "Login password of `${name}`, hashed with `mkpasswd`.";
          })
        |> lib.listToAttrs;

      users.users = lib.genAttrs withPassword (name: {
        hashedPasswordFile = config.sops.secrets."${name}-hashed-password".path;
      });
    };
  };
}
