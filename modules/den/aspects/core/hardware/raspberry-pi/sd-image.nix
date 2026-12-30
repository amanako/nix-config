{
  amanako,
  den,
  lib,
  inputs,
  ...
}: {
  den.aspects.core.hardware.raspberry-pi.sd-image = {
    description = ''
      Fallback to `nixos-raspberrypi`'s `sd-image` module (classic ext4 root, firmware on
      `/boot/firmware`) for cases where disko is not used. Prefer
      `raspberry-pi.disko-btrfs` for btrfs/impermanence.
    '';

    # It imports the board's module, which declares options used here.
    includes = [den.aspects.core.hardware.raspberry-pi.common];

    nixos = {host, ...}:
      lib.optionalAttrs (!amanako.lib.includesAspect {inherit host;} den.aspects.core.disks.disko) {
        imports = [
          inputs.nixos-raspberrypi.nixosModules.sd-image
        ];
      };
  };
}
