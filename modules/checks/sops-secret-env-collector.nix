# Tests for `security.sops.secret-env-collector`: which variables and
# units the `userSecretEnv` quirk turns into.
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    collector =
      (import ../den/aspects/security/sops-secret-env-collector.nix {inherit amanako;})
      .den
      .aspects
      .security
      .sops
      .hm;

    variable = attrs:
      {
        secret = "token";
        sopsFile = null;
        key = null;
        services = [];
      }
      // attrs;

    collect = collectWith null;

    collectWith = defaultSopsFile: userSecretEnv: let
      result = collector {
        inherit lib userSecretEnv;
        user.settings.security.sops = {
          secretsDir = "/secrets";
          inherit defaultSopsFile;
        };
        config = {
          sops = {
            placeholder = {
              token = "<token>";
              other = "<other>";
            };
            templates = result.sops.templates |> lib.mapAttrs (name: _: {path = "/run/${name}";});
          };
          systemd.user.services = {
            agent.Service.ExecStart = "agent";
            missing.Service = {};
          };
        };
      };
    in
      result;

    failures = result: result.assertions |> lib.filter (assertion: !assertion.assertion);
  in {
    checks.sops-secret-env-collector = mkEvalTests "sops-secret-env-collector" {
      testNothingWithoutContributions = {
        expr = let
          result = collect [];
        in {
          inherit (result.sops) secrets templates;
          inherit (result.systemd.user) services;
        };
        expected = {
          secrets = {};
          templates = {};
          services = {};
        };
      };

      testSecretFileDefaultsToItsName = {
        expr = (collect [{TOKEN = variable {};}]).sops.secrets;
        expected.token = {
          sopsFile = "/secrets/token.yaml";
          description = "Value of the environment variable `TOKEN`.";
        };
      };

      testDefaultSopsFileWins = {
        expr = (collectWith "/all.yaml" [{TOKEN = variable {};}]).sops.secrets.token.sopsFile;
        expected = "/all.yaml";
      };

      testServiceGetsOnlyItsOwnVariables = {
        expr =
          (collect [
            {TOKEN = variable {services = ["agent"];};}
            {OTHER = variable {secret = "other";};}
          ])
          .sops
          .templates
          |> lib.mapAttrs (_: template: template.content);
        expected = {
          "secrets.env" = ''
            OTHER="<other>"
            TOKEN="<token>"
          '';
          "agent.env" = ''
            TOKEN="<token>"
          '';
        };
      };

      testServiceWaitsForSops = {
        expr = (collect [{TOKEN = variable {services = ["agent"];};}]).systemd.user.services.agent;
        expected = {
          Unit = {
            Requires = ["sops-nix.service"];
            After = ["sops-nix.service"];
          };
          Service.EnvironmentFile = "/run/agent.env";
        };
      };

      testConflictingSecretsFail = {
        expr = lib.length (failures (collect [
          {TOKEN = variable {};}
          {TOKEN = variable {secret = "other";};}
        ]));
        expected = 1;
      };

      testUndefinedServiceFails = {
        expr =
          failures (collect [{TOKEN = variable {services = ["missing"];};}])
          |> map (failure: lib.hasInfix "`missing`, which nothing defines" failure.message);
        expected = [true];
      };
    };
  };
}
