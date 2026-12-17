{
  den,
  lib,
  ...
}: {
  den.aspects.core.hardware.facter.modules = {
    description = ''
      Hand this host's facter report to nixpkgs' `hardware.facter` modules,
      which configure initrd/kernel modules (disk, USB, keyboard, KVM), CPU
      microcode, firmware and similar from it, replacing their hand-written
      equivalents.

      Two of facter's features defer to other aspects here:

      - DHCP is off: it sets `useDHCP` per interface, which starts dhcpcd next
        to NetworkManager.
      - Graphics (GPU drivers in the initrd, `hardware.graphics`, X's
        `modesetting` driver for AMD) runs only
        when no GPU aspect manages the driver, i.e. neither
        `core.hardware.amdgpu` (early KMS) nor `core.hardware.nvidia` is in
        effect. Its module list never includes nvidia's, which only exist when
        the nvidia aspect installs the driver.

      Override either on a host with `hardware.facter.detected.{dhcp,graphics}.enable`.
    '';

    includes = [
      den.aspects.core.hardware.facter
    ];

    hostConflicts.assertions = [
      ({host, ...}: [
        {
          target = ["den.aspects.core.hardware.facter"];
          subject = ["Report missing"];
          assertion = host.settings.core.hardware.facter.report != {};
          message = {
            target,
            subject,
          }: "[${lib.concatStringsSep ", " target}]: ${lib.concatStringsSep ", " subject}: ${host.name} includes core.hardware.facter.modules but has no facter report. Generate one with `sudo just facter ${host.name}` and `git add` it, or set core.hardware.facter.reportPath.";
        }
      ])
    ];

    nixos = {
      config,
      host,
      ...
    }: let
      inherit (host.settings.core.hardware.facter) report;

      # The GPU aspects own driver loading when included. Read only what facter
      # never writes: nvidia's den settings (present when the aspect is), and
      # amdgpu's early KMS. Reading `services.xserver.videoDrivers` would
      # recurse, as facter's AMD module writes it.
      gpuAspectsManageDrivers =
        lib.hasAttrByPath ["core" "hardware" "nvidia"] host.settings
        || config.hardware.amdgpu.initrd.enable;

      # facter's own default, minus nvidia's modules (it already drops nouveau).
      graphicsModules =
        report.hardware.graphics_card or []
        |> lib.concatMap (card: card.driver_modules or [])
        |> lib.unique
        |> lib.filter (module: module != "nouveau" && !lib.hasPrefix "nvidia" module);
    in {
      hardware.facter = {
        inherit report;
        detected = {
          dhcp.enable = lib.mkDefault false;
          graphics = {
            enable = lib.mkDefault (!gpuAspectsManageDrivers);
            # A separate switch: adds X's `modesetting` driver for AMD GPUs.
            amd.enable = lib.mkDefault (!gpuAspectsManageDrivers);
          };
          boot.graphics.kernelModules = lib.mkDefault graphicsModules;
        };
      };
    };
  };
}
