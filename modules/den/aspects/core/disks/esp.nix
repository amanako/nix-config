{
  den,
  lib,
  ...
}: {
  den.aspects.core.disks.esp = {
    description = "FAT partition mounted at /boot: the EFI System Partition on UEFI machines, the firmware partition on a Raspberry Pi.";

    includes = [den.aspects.core.disks.disko];

    hostSettings = {
      size = lib.mkOption {
        type = lib.types.str;
        default = "4G";
        example = "2G";
        description = "Size of the partition.";
      };
    };

    diskoConfig = {host, ...}: {
      partitions.ESP = {
        priority = 1;
        name = "ESP";
        start = "1M";
        end = host.settings.core.disks.esp.size;
        type = "EF00";
        content = {
          type = "filesystem";
          format = "vfat";
          mountpoint = "/boot";
          mountOptions = [
            "umask=0077"
          ];
        };
      };
    };
  };
}
