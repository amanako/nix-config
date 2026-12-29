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
  # facter report. The x86_64 levels follow the x86-64 psABI. These don't change
  # once defined; add an entry when nix-cachyos-kernel gets a new target.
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

  # Empty without a facter report, when nothing is known about the CPU.
  cpuFeatures = host:
    host.settings.core.hardware.facter.report.hardware.cpu or []
    |> lib.concatMap (cpu: cpu.features or []);

  # Targets the host's CPU can run, best first: the more features a target
  # uses, the closer it fits. Only `generic` when the CPU is unknown.
  supportedUarchs = host:
    uarchFeatures
    |> lib.filterAttrs (_: needed: lib.subtractLists (cpuFeatures host) needed == [])
    |> lib.attrNames
    |> lib.sortOn (uarch: - lib.length uarchFeatures.${uarch});

  packagesName = {
    variant,
    lto,
    uarch,
    ...
  }:
    "linuxPackages-cachyos-${variant}"
    + lib.optionalString lto "-lto"
    + lib.optionalString (uarch != "generic") "-${uarch}";

  # Targets a variant is built for: most only come as `generic`.
  builtUarchs = kernels: cfg:
    lib.attrNames uarchFeatures
    |> lib.filter (uarch: kernels ? ${packagesName (cfg // {inherit uarch;})});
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

    hostSettings = {host, ...}: let
      cfg = host.settings.extra.performance.cachyos-kernel;
      kernels = inputs.nix-cachyos-kernel.legacyPackages.${host.system} or {};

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
        default =
          supportedUarchs host
          |> lib.findFirst (uarch: lib.elem uarch (builtUarchs kernels {inherit (cfg) variant lto;})) "generic";
        defaultText = "the best target the CPU in the facter report (`core.hardware.facter`) can run and the variant is built for, else \"generic\"";
        example = "x86_64-v3";
        description = ''
          CPU microarchitecture the kernel is optimized for. Best left alone on
          a host with a facter report, which picks the best one. A kernel
          built for more than the CPU supports may not boot, or crash later on
          an instruction the CPU lacks, so with a report such a target fails
          the build. Only some variants (`bore`, `latest`, `lts`) are built for
          more than `generic`.
        '';
      };
    };

    hostConflicts.warnings = [
      # Unset, `uarch` is `generic` on an unknown CPU, so this one was set by hand.
      ({host, ...}: let
        inherit (host.settings.extra.performance.cachyos-kernel) uarch;
      in
        lib.optional (cpuFeatures host == [] && uarch != "generic") {
          subject = ["extra.performance.cachyos-kernel"];
          target = ["core.hardware.facter"];
          message = ''
            extra.performance.cachyos-kernel: can't verify that the CPU of
            ${host.name} supports `uarch = "${uarch}"`, as no facter report lists
            its features. Include `core.hardware.facter` and generate a report with
            `sudo just facter ${host.name}`, or remove `uarch`.
          '';
        })
    ];

    hostConflicts.assertions = [
      ({host, ...}: let
        inherit (host.settings.extra.performance.cachyos-kernel) uarch;

        features = cpuFeatures host;
        missing = lib.subtractLists features uarchFeatures.${uarch};
      in [
        {
          subject = ["extra.performance.cachyos-kernel"];
          target = ["core.hardware.facter"];
          assertion = features == [] || missing == [];
          message = ''
            extra.performance.cachyos-kernel: `uarch = "${uarch}"` needs CPU
            features that the facter report of ${host.name} doesn't list:
            ${lib.concatStringsSep ", " missing}.
            This CPU supports, best first: ${host |> supportedUarchs |> lib.concatStringsSep ", "}.
            Remove `uarch` to have the best one picked.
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
      kernels = pkgs.cachyosKernels;
    in {
      nixpkgs.overlays = [
        inputs.nix-cachyos-kernel.overlays.pinned
      ];

      boot.kernelPackages =
        kernels.${
          packagesName cfg
        } or (throw ''
          extra.performance.cachyos-kernel: `variant = "${cfg.variant}"` isn't built
          for `uarch = "${cfg.uarch}"`, only for: ${cfg |> builtUarchs kernels |> lib.concatStringsSep ", "}.
        '');
    };
  };
}
