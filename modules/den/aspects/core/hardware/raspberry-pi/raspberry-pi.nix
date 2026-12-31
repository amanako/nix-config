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
in {
  flake-file = {
    inputs.nixos-raspberrypi = {
      url = "github:nvmd/nixos-raspberrypi";

      # Keep upstream's own nixpkgs pin (nixos-26.05). Its binary cache is
      # built against that exact rev; following our unstable `nixpkgs`
      # changes the kernel config/build inputs, so every lookup misses and
      # the aarch64 kernel is compiled locally. `nix-auto-follow` is told to
      # ignore this input (see entry-point/flake-file.nix) so the pin sticks.
    };

    nixConfig = {
      extra-substituters = ["https://nixos-raspberrypi.cachix.org"];
      extra-trusted-public-keys = ["nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="];
    };
  };

  den.aspects.core.hardware.raspberry-pi = {
    description = ''
      Raspberry Pi board support using the `nixos-raspberrypi` flake.
      Provides the kernel, firmware, device trees and bootloader for the
      supported boards (Pi 02, 3, 4, 5). See `board` setting to pick one.

      The root filesystem comes from `raspberry-pi.disko-btrfs` or
      `raspberry-pi.sd-image`.

      Reference: https://github.com/nvmd/nixos-raspberrypi
    '';

    hostSettings = {
      board = mkOption {
        type = types.enum [
          "raspberry-pi-02"
          "raspberry-pi-3"
          "raspberry-pi-4"
          "raspberry-pi-5"
        ];
        example = "raspberry-pi-4";
        description = ''
          Raspberry Pi board model to enable support for. Setting this also
          pulls in the matching base kernel/firmware/bootloader modules from
          `nixos-raspberrypi`.
        '';
      };

      enableVc4 = mkOption {
        type = types.bool;
        default = false;
        example = true;
        description = ''
          Enable the VC4 graphics driver, required for display output. On a Pi 5
          it covers HDMI only: displays on its RP1 chip (e.g. DSI) need upstream's
          `display-rp1` module.
        '';
      };
    };

    nixos = {
      config,
      host,
      pkgs,
      ...
    }: let
      inherit (host.settings.core.hardware.raspberry-pi) board enableVc4;
    in {
      # Pi support is opted into by including this aspect (directly or through
      # one of its subaspects). Fail loudly if a non-Pi host pulls it in by
      # mistake instead of silently swapping its kernel and bootloader.
      assertions = [
        {
          assertion = pkgs.stdenv.hostPlatform.isAarch64;
          message = "core.hardware.raspberry-pi: host ${config.networking.hostName} is ${pkgs.stdenv.hostPlatform.system}, but the Raspberry Pi boards supported here are aarch64-linux only.";
        }
      ];

      # The upstream `nixos-raspberrypi` board modules (e.g.
      # `nixosModules.raspberry-pi-4.base`) declare `nixos-raspberrypi` as a
      # module argument. The upstream README mandates passing it via
      # `specialArgs` when consuming the modules with `nixpkgs.lib.nixosSystem`
      # directly (see upstream #144 / #156 / discussion #73).
      #
      # den owns `nixosConfigurations` construction and its `specialArgs`, so we
      # can't use `nixos-raspberrypi.lib.nixosSystem` (which would sidestep den's
      # host/aspect machinery and inject extra cache/overlay defaults). Injecting
      # via `_module.args` is the den-compatible way to satisfy that contract.
      _module.args.nixos-raspberrypi = inputs.nixos-raspberrypi;

      imports =
        [
          # Overlays: bring in vendor + RPi-optimized packages and inject the
          # `pkgs.rpi` namespace into the global scope.
          inputs.nixos-raspberrypi.lib.inject-overlays
          # Trust the upstream RPi binary cache so we don't rebuild the kernel.
          inputs.nixos-raspberrypi.nixosModules.trusted-nix-caches
          # Kernel, firmware and bootloader of the board. Its kernel is
          # maintained upstream: do NOT override `boot.kernelPackages` with
          # nixpkgs' `linux_rpi4`, a deprecated series slated for removal.
          inputs.nixos-raspberrypi.nixosModules.${board}.base
        ]
        ++ lib.optional enableVc4 inputs.nixos-raspberrypi.nixosModules.raspberry-pi-4.display-vc4;

      nixpkgs.overlays = [
        (final: prev: {
          # The Pi kernel (and its external ZFS module) are built by
          # nixos-raspberrypi's own nixpkgs pin (26.05), whose kernel modules
          # predate the `modules.cer` file that the 26.11 kmod aggregator
          # unconditionally copies when assembling module trees (the NixOS
          # `system.modulesTree` and disko's image-builder VM). Assemble those
          # trees with the matching 26.05 aggregator instead.
          aggregateModules =
            inputs.nixos-raspberrypi.legacyPackages.${final.stdenv.hostPlatform.system}.aggregateModules;
        })
      ];

      # A Pi usually has no battery-backed clock, so it boots with a wrong time. NixOS
      # has nothing that delays `time-sync.target` until the time is right, so services
      # ordered after it (e.g. `sys.grafana`) would start too early.
      systemd.services.wait-for-clock-sync = {
        description = "Wait until the system clock is synchronized";
        wantedBy = ["time-sync.target"];
        before = ["time-sync.target"];
        after = ["systemd-timesyncd.service"];
        wants = ["systemd-timesyncd.service"];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = "${config.systemd.package}/lib/systemd/systemd-time-wait-sync";
          TimeoutStartSec = "30s"; # don't hang boot forever if there's no network
        };
      };

      # On by default upstream, so this also turns it off.
      hardware.raspberry-pi.config.all.dt-overlays.vc4-kms-v3d.enable = enableVc4;
    };
  };
}
