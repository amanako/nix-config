# Tests for `amanako.lib.sopsAssertions` (modules/den/lib/sops-assertions.nix):
# each mistake with a secret is reported, and correct secrets aren't.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    hostTest = {
      name = "host test";
      key = "age1host";
    };
    ana = {
      name = "user ana";
      key = "age1ana";
    };
    ben = {
      name = "user ben";
      key = "age1ben";
    };

    # What sops leaves readable in an encrypted file.
    encrypted = builtins.toFile "encrypted.yaml" ''
      token: ENC[data]
      nested:
        key: ENC[data]
      sops:
        age:
          - recipient: age1host
          - recipient: age1ben
    '';

    failuresOf = attrs: secret:
      amanako.lib.sopsAssertions ({
          entity = "host test";
          publicKey = "age1host";
          publicKeyOption = "the.option";
          publicKeyCommand = "print-key";
          recipients = [hostTest ana];
          everyone = [hostTest ana ben];
          secrets.example =
            {
              sopsFile = encrypted;
              key = "token";
              format = "yaml";
            }
            // secret;
        }
        // attrs)
      |> lib.filter (assertion: !assertion.assertion)
      |> map (assertion: assertion.message);

    reports = text: messages: lib.length messages == 1 && lib.hasInfix text (lib.head messages);
  in {
    checks.sops-assertions = mkEvalTests "sops-assertions" {
      testCommentsAreNotKeys = {
        expr = amanako.lib.sopsYamlKeys (builtins.toFile "commented.yaml" ''
          #ENC[AES256_GCM,data:abc,iv:def,tag:ghi,type:comment]
          token: ENC[data]
          sops:
            age: []
        '');
        expected = ["token"];
      };

      testCorrectSecret = {
        expr = failuresOf {} {};
        expected = [];
      };

      testNestedKey = {
        expr = failuresOf {} {key = "nested/key";};
        expected = [];
      };

      testMissingFile = {
        expr = failuresOf {} {sopsFile = ./does-not-exist.yaml;} |> reports "modules/checks/does-not-exist.yaml doesn't exist";
        expected = true;
      };

      testMissingFileNamesItsFutureReaders = {
        expr = failuresOf {} {sopsFile = ./does-not-exist.yaml;} |> reports "one of: host test, user ana.";
        expected = true;
      };

      testWrongRecipientNamesWhoCanFixIt = {
        expr = failuresOf {publicKey = "age1other";} {} |> reports "now: host test, user ben.";
        expected = true;
      };

      testUnknownRecipientsMeanStartingOver = {
        expr =
          failuresOf {
            publicKey = "age1other";
            everyone = [ana];
          } {}
          |> reports "create it again";
        expected = true;
      };

      testMissingBinaryFileNamesItsFormat = {
        expr =
          failuresOf {} {
            sopsFile = ./does-not-exist.json;
            format = "binary";
          }
          |> reports "--input-type binary --output-type binary";
        expected = true;
      };

      testWrongRecipient = {
        expr = failuresOf {publicKey = "age1other";} {} |> reports "isn't encrypted for host test";
        expected = true;
      };

      testMissingKey = {
        expr = failuresOf {} {key = "tok";} |> reports "has no key `tok`";
        expected = true;
      };

      testMissingPublicKey = {
        expr = failuresOf {publicKey = null;} {} |> reports "print-key";
        expected = true;
      };
    };
  };
}
