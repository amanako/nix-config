# Tests for `extra.performance.cachyos-kernel`: which `uarch` is picked for a
# CPU and variant, and that targets which can't work are reported.
{lib, ...}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    # `bore` is built for every target, `rt-bore` only for `generic`.
    kernels =
      [
        "bore"
        "bore-x86_64-v2"
        "bore-x86_64-v3"
        "bore-x86_64-v4"
        "bore-zen4"
        "bore-lto"
        "bore-lto-x86_64-v2"
        "rt-bore"
      ]
      |> map (name: lib.nameValuePair "linuxPackages-cachyos-${name}" name)
      |> lib.listToAttrs;

    aspect =
      (import ../den/aspects/extra/performance/cachyos-kernel.nix {
        inherit lib;
        inputs.nix-cachyos-kernel.legacyPackages.x86_64-linux = kernels;
      })
      .den
      .aspects
      .extra
      .performance
      .cachyos-kernel;

    v2 = ["cx16" "lahf_lm" "popcnt" "sse4_1" "sse4_2" "ssse3"];
    v3 = v2 ++ ["abm" "avx" "avx2" "bmi1" "bmi2" "f16c" "fma" "movbe" "xsave"];
    v4 = v3 ++ ["avx512bw" "avx512cd" "avx512dq" "avx512f" "avx512vl"];
    zen2 = v3 ++ ["clzero" "sse4a"];
    zen4 = v4 ++ ["avx512_bf16" "avx512_vnni" "clzero" "gfni" "sse4a" "vaes"];

    # A host whose CPU has `features`, `null` meaning no facter report. Without
    # `uarch` in `kernel` it gets the aspect's default.
    mkHost = features: kernel: let
      host = {
        name = "test";
        system = "x86_64-linux";
        settings =
          {
            extra.performance.cachyos-kernel =
              {
                variant = "bore";
                lto = false;
                uarch = (aspect.hostSettings {inherit host;}).uarch.default;
              }
              // kernel;
          }
          // lib.optionalAttrs (features != null) {
            core.hardware.facter.report.hardware.cpu = [{inherit features;}];
          };
      };
    in
      host;

    uarchOf = features: kernel: (mkHost features kernel).settings.extra.performance.cachyos-kernel.uarch;

    kernelOf = features: kernel:
      (aspect.nixos {
        host = mkHost features kernel;
        pkgs.cachyosKernels = kernels;
      })
      .boot
      .kernelPackages;

    entriesOf = kind: features: kernel:
      aspect.hostConflicts.${kind}
      |> lib.concatMap (entry: entry {host = mkHost features kernel;});

    failuresOf = features: kernel:
      entriesOf "assertions" features kernel
      |> lib.filter (entry: !entry.assertion)
      |> map (entry: entry.message);

    warningsOf = features: kernel: entriesOf "warnings" features kernel |> map (entry: entry.message);

    reports = text: messages: lib.length messages == 1 && lib.hasInfix text (lib.head messages);
  in {
    checks.cachyos-kernel = mkEvalTests "cachyos-kernel" {
      testPicksBestForCpu = {
        expr = [[] v2 v3 zen2 v4 zen4] |> map (features: uarchOf features {});
        expected = ["generic" "x86_64-v2" "x86_64-v3" "x86_64-v3" "x86_64-v4" "zen4"];
      };

      testPicksGenericWithoutReport = {
        expr = uarchOf null {};
        expected = "generic";
      };

      testPicksOnlyWhatTheVariantIsBuiltFor = {
        expr = kernelOf zen4 {variant = "rt-bore";};
        expected = "rt-bore";
      };

      testPicksNextBestBuild = {
        expr = kernelOf zen4 {lto = true;};
        expected = "bore-lto-x86_64-v2";
      };

      testPickedIsNeverReported = {
        expr =
          [null [] v2 zen2 zen4]
          |> lib.concatMap (features: failuresOf features {} ++ warningsOf features {});
        expected = [];
      };

      testUnsupportedFails = {
        expr = failuresOf zen2 {uarch = "zen4";} |> reports "best first: x86_64-v3, x86_64-v2, generic.";
        expected = true;
      };

      testLowerThanSupportedIsFine = {
        expr = failuresOf zen4 {uarch = "x86_64-v2";};
        expected = [];
      };

      testUnverifiableWarns = {
        expr = warningsOf null {uarch = "zen4";} |> reports "can't verify";
        expected = true;
      };

      testUnverifiableDoesNotFail = {
        expr = failuresOf null {uarch = "zen4";};
        expected = [];
      };

      testVerifiedDoesNotWarn = {
        expr = warningsOf zen4 {uarch = "zen4";};
        expected = [];
      };

      testUnbuiltThrows = {
        expr = throws (kernelOf zen4 {
          variant = "rt-bore";
          uarch = "zen4";
        });
        expected = true;
      };
    };
  };
}
