{
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # CPU features each target builds for, as named in /proc/cpuinfo and the
  # facter report. The x86_64 levels follow the x86-64 psABI.
  uarchFeatures = let
    v2 = ["cx16" "lahf_lm" "popcnt" "sse4_1" "sse4_2" "ssse3"];
    v3 = v2 ++ ["abm" "avx" "avx2" "bmi1" "bmi2" "f16c" "fma" "movbe" "xsave"];
    v4 = v3 ++ ["avx512bw" "avx512cd" "avx512dq" "avx512f" "avx512vl"];
  in {
    generic = [];
    x86_64-v2 = v2;
    x86_64-v3 = v3;
    x86_64-v4 = v4;
    zen4 = v4 ++ ["avx512_bf16" "avx512_vnni" "clzero" "gfni" "sse4a" "vaes"];
  };
in {
  flake-file = {
    inputs.nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    nixConfig = {
      extra-substituters = ["https://cache.lantian.pub/lantian"];
      extra-trusted-public-keys = ["lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="];
    };
  };

  den.aspects.extra.performance.cachyos-kernel = {
    description = "CachyOS Linux kernel with various scheduler and optimization variants.";

    hostSettings = let
      variants = [
        "bore"
        "latest"
        "bmq"
        "lts"
        "hardened"
        "deckify"
        "rt-bore"
        "server"
        "rc"
        "eevdf"
      ];
    in {
      variant = mkOption {
        type = lib.types.enum variants;
        default = "bore";
        example = "rt-bore";
        description = ''
          Kernel scheduler/variant.
          See https://github.com/xddxdd/nix-cachyos-kernel for details.
        '';
      };

      lto = mkOption {
        type = types.bool;
        default = false;
        example = true;
        description = "Enable Clang+ThinLTO compilation.";
      };

      uarch = mkOption {
        type = types.enum (lib.attrNames uarchFeatures);
        default = "generic";
        example = "zen4";
        description = ''
          CPU microarchitecture optimization target. A kernel built for more
          than the CPU supports may not boot, or crash later on an instruction
          the CPU lacks. With a facter report (`core.hardware.facter`),
          a target the CPU can't run fails the build.
        '';
      };
    };

    hostConflicts.assertions = [
      ({host, ...}: let
        inherit (host.settings.extra.performance.cachyos-kernel) uarch;

        cpus = host.settings.core.hardware.facter.report.hardware.cpu or [];
        # Empty without a report, when nothing is known about the CPU.
        features = cpus |> lib.concatMap (cpu: cpu.features or []);

        missing = lib.subtractLists features uarchFeatures.${uarch};
        supported =
          uarchFeatures
          |> lib.filterAttrs (_: needed: lib.subtractLists features needed == [])
          |> lib.attrNames;
      in [
        {
          subject = ["extra.performance.cachyos-kernel"];
          target = ["core.hardware.facter"];
          assertion = features == [] || missing == [];
          message = ''
            extra.performance.cachyos-kernel: `uarch = "${uarch}"` needs CPU
            features that the facter report of ${host.name} doesn't list:
            ${lib.concatStringsSep ", " missing}.
            This CPU supports: ${lib.concatStringsSep ", " supported}.
          '';
        }
      ])
    ];

    nixos = {
      host,
      pkgs,
      ...
    }: let
      cfg = host.settings.extra.performance.cachyos-kernel;
      pkgName =
        "cachyos-${cfg.variant}"
        + lib.optionalString cfg.lto "-lto"
        + lib.optionalString (cfg.uarch != "generic") "-${cfg.uarch}";
    in {
      nixpkgs.overlays = [
        inputs.nix-cachyos-kernel.overlays.pinned
      ];

      boot.kernelPackages = pkgs.cachyosKernels."linuxPackages-${pkgName}";
    };
  };
}
