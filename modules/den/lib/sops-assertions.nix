# - `amanako.lib.sopsAssertions`: checks on an entity's `sops.secrets` that name
#   the mistake and the command fixing it, at evaluation. Left to sops-nix, a
#   missing file is a bare "No such file or directory" and a file encrypted for
#   another key fails only at activation.
# - `amanako.lib.sopsYamlKeys file`: the top-level keys of an encrypted YAML
#   file, which sops leaves readable, or `[]` if it doesn't exist.
{
  config,
  inputs,
  lib,
  ...
}: {
  amanako.lib.sopsYamlKeys = file:
    lib.optionals (builtins.pathExists file) (
      builtins.readFile file
      |> lib.splitString "\n"
      # Not `#`: an encrypted comment is `#ENC[AES256_GCM,data:...`.
      |> map (builtins.match ''"?([^"# :][^" :]*)"?:.*'')
      |> lib.filter (match: match != null)
      |> map lib.head
      # sops' own metadata.
      |> lib.remove "sops"
    );

  amanako.lib.sopsAssertions = {
    # "host <name>", as it reads in messages.
    entity,
    # The entity's age public key, and the option setting it.
    publicKey,
    publicKeyOption,
    # Command printing the public key.
    publicKeyCommand,
    # Who the entity's secrets are encrypted for, and everyone with a public
    # key: lists from `amanako.lib.sopsRecipients`.
    recipients,
    everyone,
    # The entity's `config.sops.secrets`.
    secrets,
  }: let
    names = list:
      list
      |> map (recipient: recipient.name)
      |> lib.unique
      |> lib.concatStringsSep ", ";

    relative = file:
      toString file
      |> builtins.unsafeDiscardStringContext
      |> lib.removePrefix "${builtins.unsafeDiscardStringContext (toString inputs.self)}/";

    readers = content: everyone |> lib.filter (recipient: lib.hasInfix recipient.key content);

    checkSecret = name: secret: let
      path = relative secret.sopsFile;
      content = builtins.readFile secret.sopsFile;
      isBinary = secret.format == "binary";
      # Only names are readable in an encrypted file; nested keys are left to
      # sops-nix, which validates them at build time.
      topKey = secret.key |> lib.splitString "/" |> lib.head;
      hasKey = lib.elem topKey (config.amanako.lib.sopsYamlKeys secret.sopsFile);
    in
      if !(builtins.pathExists secret.sopsFile)
      then ''
        ${name}: ${path} doesn't exist.
        Create it with `just secret ${path}${lib.optionalString isBinary " --input-type binary --output-type binary"}`, ${
          if isBinary
          then "pasting the whole file"
          else "adding the key `${secret.key}`"
        }.
        Anyone with this repository can: encrypting needs only public keys. Reading or editing it
        afterwards takes the private key of one of: ${names recipients}.
        If it already exists, run `git add` on it: Nix can't see untracked files.
      ''
      else if publicKey != null && !(lib.hasInfix publicKey content)
      then ''
        ${name}: ${path} isn't encrypted for ${entity} (${publicKey}), which couldn't decrypt it.
        ${
          if readers content == []
          then "No known key can decrypt it, so delete it and create it again with `just secret ${path}`."
          else "`just secrets-sync` fixes it, run by someone who can decrypt it now: ${names (readers content)}."
        }
      ''
      else if secret.format == "yaml" && !hasKey
      then ''
        ${name}: ${path} has no key `${topKey}`.
        Add it with `just secret ${path}`, or point the secret's `key` at an existing one.
        Editing takes the private key of one of: ${names (readers content)}.
      ''
      else null;
  in
    [
      {
        assertion = publicKey != null;
        message = ''
          ${entity} has no age public key, so nothing can be encrypted for it.
          Print it with `${publicKeyCommand}`, set it as `${publicKeyOption}` and run `just secrets-sync`.
        '';
      }
    ]
    ++ (secrets
      |> lib.mapAttrsToList checkSecret
      |> lib.filter (message: message != null)
      |> map (message: {
        assertion = false;
        inherit message;
      }));
}
