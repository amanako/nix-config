{
  amanako,
  den,
  inputs,
  lib,
  ...
}: {
  den.aspects.core.hardware.raspberry-pi.sd-image = {
    description = ''
      SD card image from `nixos-raspberrypi`'s `sd-image` module (classic ext4 root,
      firmware on `/boot/firmware`), for a Pi without disko. Prefer
      the `core.disks` aspects, which btrfs and impermanence need.
    '';

    includes = [den.aspects.core.hardware.raspberry-pi];

    nixos = {host, ...}: let
      withDisko = amanako.lib.includesAspect {inherit host;} den.aspects.core.disks.disko;
    in {
      # Both define the root filesystem. Leave the module out, so that the
      # assertion is reported and not the conflict.
      imports = lib.optional (!withDisko) inputs.nixos-raspberrypi.nixosModules.sd-image;

      assertions = [
        {
          assertion = !withDisko;
          message = "core.hardware.raspberry-pi.sd-image: host ${host.name} also includes core.disks.disko, and both define the root filesystem. Include only one.";
        }
      ];
    };
  };
}
