{
  den,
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
  flake-file.inputs.disko.url = "github:nix-community/disko";

  den.aspects.core.disks = {
    description = ''
      Declarative disk layout with disko. The partitions and subvolumes come from
      the aspects below this one, such as `core.disks.esp` and
      `core.disks.root-btrfs`, which include it.

      Actual partitioning happens when running the script accessible as
      `.#diskoScripts.<host>` in the repository, runnable via `just disko`.

      Also enables disko's image builder, so `.#images.<host>` (`just image
      <host>`) produces a bootable raw disk image carrying this host's disko
      layout. The builder VM runs as `aarch64-linux`/`x86_64-linux` matching
      the host; build it on matching hardware (or via a remote builder).
    '';

    includes = [
      den.aspects.core.disks.disko-collector
      den.aspects.core.disks.image-builder
    ];

    hostSettings = {host, ...}: {
      devicePath = mkOption {
        type = types.str;
        example = "/dev/disk/by-id/ata-QEMU_HARDDISK_QM00001";
        description = "Path to disk device to be formatted.";
      };

      diskName = mkOption {
        type = types.str;
        default = host.name;
        defaultText = lib.literalExpression "host.name";
        example = "main";
        description = ''
          Name of the disk in its partition labels (`disk-<diskName>-<partition>`).
          disko finds partitions by label, both when installing and in the
          running system, so it must differ from the disks of the machine you
          install from. Changing it on an installed host leaves that host
          unable to boot until its partitions are relabelled.
        '';
      };

      imageName = mkOption {
        type = types.str;
        default = "main";
        example = "nixos";
        description = "Base name of the generated raw disk image file (e.g. `main.raw`).";
      };

      imageSize = mkOption {
        type = types.str;
        default = "44G";
        example = "32G";
        description = ''
          Size of the generated raw disk image, as passed to `qemu-img create`.
          The main partition fills the whole image, so this must fit the host's
          store closure (see `nix path-info -Sh
          .#nixosConfigurations.<host>.config.system.build.toplevel`) plus the
          swapfile baked in by `swap` (`size`) plus the ESP.
          The file is sparse until populated, so an over-generous size only
          costs real space while building. Downsize per host to keep images
          lean, e.g.:

          ```nix
          core.disks.imageSize = "24G";
          ```
        '';
      };
    };

    nixos = {host, ...}: let
      cfg = host.settings.core.disks;
    in {
      imports = [
        inputs.disko.nixosModules.disko
      ];

      disko.devices.disk.main = {
        imageName = lib.mkDefault cfg.imageName;
        imageSize = lib.mkDefault cfg.imageSize;
      };
    };
  };
}
