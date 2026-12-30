# Tests for `hostSecrets`: its generated settings (modules/den/lib/secret-ref.nix)
# and `security.host-secrets-collector`. Sops is opt-in, and a host without it
# provides the file itself.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    collector =
      (import ../den/aspects/security/host-secrets-collector.nix {inherit amanako;})
      .den
      .aspects
      .security
      .host-secrets-collector
      .nixos;

    token = {
      name = "example-token";
      file = "example.yaml";
      key = "token";
      format = null;
      owner = "example";
      restartUnits = ["example.service"];
      description = "Token.";
      nixos = {path, ...}: {services.example.tokenFile = path;};
    };

    evalHost = {
      withSops,
      own ? {},
      defaultSopsFile ? null,
    }: let
      host = {
        name = "test";
        # What `amanako.lib.includesAspect` reads.
        id_hash = "test";
        __pathSetByScope.test = lib.optionalAttrs withSops {"security/sops" = true;};
        secrets = [
          (token
            // {
              aspect = ["sys" "example"];
              setting = "token";
            })
        ];
        settings = {
          security.sops = {
            secretsDir = "/secrets";
            inherit defaultSopsFile;
          };
          sys.example =
            (lib.evalModules {
              modules = [
                {options = amanako.lib.hostSecretOptions host {inherit token;};}
                own
              ];
            })
            .config;
        };
      };
      config.sops.secrets.example-token.path = "/run/secrets/example-token";
      module =
        (collector {inherit host config lib;}).imports
        |> lib.foldl' lib.recursiveUpdate {};
    in {
      options = lib.attrNames host.settings.sys.example;
      path = module.services.example.tokenFile;
      declared = module.sops.secrets or {};
      failures = module.assertions |> lib.filter (assertion: !assertion.assertion) |> lib.length;
    };
  in {
    checks.host-secrets = mkEvalTests "host-secrets" {
      testWithSops = {
        expr = evalHost {withSops = true;};
        expected = {
          options = ["token" "tokenFile"];
          path = "/run/secrets/example-token";
          declared.example-token = {
            sopsFile = "/secrets/example.yaml";
            key = "token";
            description = "Token.";
            owner = "example";
            restartUnits = ["example.service"];
          };
          failures = 0;
        };
      };

      testWithoutSopsNeedsAFile = {
        expr = removeAttrs (evalHost {withSops = false;}) ["path"];
        expected = {
          options = ["tokenFile"];
          declared = {};
          failures = 1;
        };
      };

      testOwnFile = {
        expr = evalHost {
          withSops = false;
          own.tokenFile = "/own/token";
        };
        expected = {
          options = ["tokenFile"];
          path = "/own/token";
          declared = {};
          failures = 0;
        };
      };

      testOwnFileWinsOverSops = {
        expr =
          (evalHost {
            withSops = true;
            own.tokenFile = "/own/token";
          })
          .declared;
        expected = {};
      };

      # One file for everything: secrets are told apart by their own name.
      testDefaultSopsFile = {
        expr =
          (evalHost {
            withSops = true;
            defaultSopsFile = "/all.yaml";
          })
          .declared
          .example-token;
        expected = {
          sopsFile = "/all.yaml";
          description = "Token.";
          owner = "example";
          restartUnits = ["example.service"];
        };
      };
    };
  };
}
