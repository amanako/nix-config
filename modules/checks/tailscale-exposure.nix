# Tests for the port checks of `amanako.lib.mkTailscaleExposureAspect`
# (modules/den/lib/mk-tailscale-exposure.nix).
{
  lib,
  amanako,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    failures = {
      port,
      mode ? "serve",
      flags ? [],
    }: let
      aspect = amanako.lib.mkTailscaleExposureAspect {
        name = "test";
        outwardPort = 443;
        localPort = 80;
      };
    in
      # The module is a `lib.mkMerge`.
      (aspect.nixos {
        host = {
          name = "box";
          settings.sys.tailscale-exposure.test = {
            inherit mode;
            outwardPort = port;
          };
        };
        config.services.tailscale = {
          package = pkgs.tailscale;
          extraSetFlags = flags;
          extraUpFlags = [];
        };
      })
      .contents
      |> lib.concatMap (module: module.assertions or [])
      |> lib.filter (assertion: !assertion.assertion)
      |> lib.length;
  in {
    checks.tailscale-exposure = mkEvalTests "tailscale-exposure" {
      testPort22WithTailscaleSsh = {
        expr = failures {
          port = 22;
          flags = ["--ssh"];
        };
        expected = 1;
      };

      testPort22WithoutTailscaleSsh = {
        expr = failures {port = 22;};
        expected = 0;
      };

      testOtherPortWithTailscaleSsh = {
        expr = failures {
          port = 2222;
          flags = ["--ssh"];
        };
        expected = 0;
      };

      testFunnelPorts = {
        expr =
          [443 2222]
          |> map (port:
            failures {
              inherit port;
              mode = "funnel";
            });
        expected = [0 1];
      };
    };
  };
}
