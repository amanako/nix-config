# Tests for `basic.clock-sync-collector`: which services wait for the clock.
{lib, ...}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests;

    collector =
      (import ../den/aspects/basic/clock-sync-collector.nix {
        inherit lib;
        den.aspects.basic.time = {};
      })
      .den
      .aspects
      .basic
      .clock-sync-collector
      .nixos;

    servicesOf = needsCorrectClock:
      (lib.evalModules {
        modules = [
          {
            options.systemd.services = lib.mkOption {
              type = lib.types.attrsOf (lib.types.attrsOf lib.types.anything);
              default = {};
            };
          }
          (collector {
            inherit needsCorrectClock;
            config.systemd.package = "/systemd";
          })
        ];
      }).config.systemd.services;

    waiting = {
      after = ["time-sync.target"];
      wants = ["time-sync.target"];
    };
  in {
    checks.clock-sync-collector = mkEvalTests "clock-sync-collector" {
      testNothingWithoutServices = {
        expr = servicesOf [];
        expected = {};
      };

      testServicesWait = {
        expr = removeAttrs (servicesOf ["a" "b"]) ["wait-for-clock-sync"];
        expected = {
          a = waiting;
          b = waiting;
        };
      };

      testSameServiceTwice = {
        expr = (servicesOf ["a" "a"]).a;
        expected = waiting;
      };

      testTargetWaitsForClock = {
        expr = (servicesOf ["a"]).wait-for-clock-sync.before;
        expected = ["time-sync.target"];
      };
    };
  };
}
