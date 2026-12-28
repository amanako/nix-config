# `amanako.lib.mkSopsConfig hosts`: the text of `.sops.yaml`, deciding who can
# decrypt each secrets directory (`amanako.lib.sopsRecipients`).
#
# - Host secrets: the host itself, its primary users and, on a server, primary
#   users of other hosts that signed up with `sops.managesServers`.
# - User secrets: that user.
#
# Entities without a public key are left out.
{
  config,
  lib,
  ...
}: {
  # Who can decrypt, as `{name; key;}`: `host <host>` and `user <userName>`, given
  # all hosts; `all` lists everyone.
  amanako.lib.sopsRecipients = hosts: let
    hostKey = host: lib.attrByPath ["security" "sops" "publicKey"] null host.settings;
    isServer = host: lib.attrByPath ["core" "hardware" "deviceType"] null host.settings == "server";

    usersOf = host: host.users |> lib.attrValues |> lib.filter (user: user.sops.agePublicKey != null);
    users = hosts |> lib.concatMap usersOf;

    hostRecipient = host:
      lib.optional (hostKey host != null) {
        name = "host ${host.name}";
        key = hostKey host;
      };

    userRecipient = user: {
      name = "user ${user.userName}";
      key = user.sops.agePublicKey;
    };
  in {
    all = ((hosts |> lib.concatMap hostRecipient) ++ (users |> map userRecipient)) |> lib.unique;

    host = host:
      hostRecipient host
      ++ (usersOf host
        |> lib.filter (user: user.isPrimaryUser)
        |> map userRecipient)
      ++ (users
        |> lib.filter (user: isServer host && user.isPrimaryUser && user.sops.managesServers)
        |> map userRecipient)
      |> lib.unique;

    # The same user on several hosts may use a different key on each.
    user = userName:
      users
      |> lib.filter (user: user.userName == userName)
      |> map userRecipient
      |> lib.unique;
  };

  amanako.lib.mkSopsConfig = hosts: let
    recipients = config.amanako.lib.sopsRecipients hosts;

    mkRule = directory: recipients:
      ''
        - path_regex: ^assets/${lib.escapeRegex directory}/secrets/.*\.(yaml|json|env|ini)$
          key_groups:
            - age:
      ''
      + (recipients
        |> lib.concatMapStrings (recipient: "        - ${recipient.key} # ${recipient.name}\n"));

    hostRules =
      hosts
      |> lib.filter (host: lib.attrByPath ["security" "sops" "publicKey"] null host.settings != null)
      |> map (host: mkRule "hosts/${host.name}" (recipients.host host));

    userRules =
      hosts
      |> lib.concatMap (host: lib.attrNames host.users |> map (name: host.users.${name}.userName))
      |> lib.unique
      |> lib.naturalSort
      |> lib.filter (name: recipients.user name != [])
      |> map (name: mkRule "users/${name}" (recipients.user name));
  in
    ''
      # Generated from the hosts' and users' public keys by `just files`; don't
      # edit it. After a change run `just secrets-sync` to update who can decrypt existing
      # secrets. See docs/sops-secrets.md.
      creation_rules:
    ''
    + (hostRules
      ++ userRules
      |> lib.concatStringsSep "\n"
      |> lib.splitString "\n"
      |> map (line: lib.optionalString (line != "") "  ${line}")
      |> lib.concatStringsSep "\n");
}
