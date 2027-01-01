# Tests for `core.hardware.nvidia`: it works without `basic.machine.gpus` (no
# facter report and nothing listed by hand), and reports a `primeMode` that
# can't work, or that the host has no such GPU.
{
  amanako,
  lib,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    aspect =
      (import ../den/aspects/core/hardware/nvidia.nix {
        inherit amanako lib;
        den.batteries.unfree = _: {};
      })
      .den
      .aspects
      .core
      .hardware
      .nvidia;

    gpu = manufacturer: busId: {inherit manufacturer busId;};
    nvidia = gpu "nvidia" "PCI:1:0:0";
    amd = gpu "amd" "PCI:5:0:0";

    mkHost = gpus: primeMode: {
      name = "test";
      settings = {
        basic.machine = {
          inherit gpus;
          type = "desktop";
        };
        core.hardware.nvidia = {
          inherit primeMode;
          package = "stable";
          open = true;
        };
      };
    };

    config.boot.kernelPackages = {
      kernel.version = "1";
      nvidiaPackages.stable = "driver";
    };

    nixosOf = gpus: primeMode:
      aspect.nixos {
        inherit config;
        host = mkHost gpus primeMode;
      };

    driversOf = gpus: (nixosOf gpus null).services.xserver.videoDrivers;

    failuresOf = gpus: primeMode:
      aspect.hostConflicts.assertions
      |> lib.concatMap (entry:
        entry {
          inherit config;
          host = mkHost gpus primeMode;
        })
      |> lib.filter (entry: !entry.assertion)
      |> map (entry: entry.message);

    # `report` is the facter report, `{}` meaning none.
    warningsOf = report: gpus: let
      host = lib.recursiveUpdate (mkHost gpus null) {settings.core.hardware.facter = {inherit report;};};
    in
      aspect.hostConflicts.warnings
      |> lib.concatMap (entry: entry {inherit host;})
      |> map (entry: entry.message);

    reports = text: messages: lib.length messages == 1 && lib.hasInfix text (lib.head messages);
  in {
    checks.nvidia = mkEvalTests "nvidia" {
      testInstallsDriverWithoutGpus = {
        expr = driversOf [];
        expected = ["nvidia"];
      };

      testInstallsDriverWhenOnlyAnotherGpuIsListed = {
        expr = driversOf [amd];
        expected = ["amdgpu" "nvidia"];
      };

      testKeepsOrderOfGpus = {
        expr = [(driversOf [nvidia amd]) (driversOf [amd nvidia])];
        expected = [["nvidia" "amdgpu"] ["amdgpu" "nvidia"]];
      };

      testWithoutPrimeAnyGpusAreFine = {
        expr = [[] [nvidia] [nvidia nvidia] [(gpu "nvidia" "")]] |> lib.concatMap (gpus: failuresOf gpus null);
        expected = [];
      };

      testWarnsWithoutSuchGpu = {
        expr = [
          (warningsOf {} [amd] |> reports "lists: amd.")
          (warningsOf {hardware = {};} [] |> reports "lists: none.")
        ];
        expected = [true true];
      };

      testDoesNotWarnWithItOrWhenUnknown = {
        expr = warningsOf {hardware = {};} [amd nvidia] ++ warningsOf {} [];
        expected = [];
      };

      testPrimeWithTwoGpusIsFine = {
        expr = failuresOf [nvidia amd] "offload";
        expected = [];
      };

      testPrimeWithoutGpusFails = {
        expr = failuresOf [] "offload" |> reports "It lists: none.";
        expected = true;
      };

      testPrimeWithoutNvidiaFails = {
        expr = failuresOf [amd (gpu "intel" "PCI:0:2:0")] "offload" |> reports "It lists: amd, intel.";
        expected = true;
      };

      testPrimeWithRepeatedManufacturerFails = {
        expr = failuresOf [nvidia nvidia] "offload" |> reports "at most once";
        expected = true;
      };

      testPrimeWithoutBusIdFails = {
        expr = failuresOf [(gpu "nvidia" "") amd] "offload" |> reports "`busId`";
        expected = true;
      };
    };
  };
}
