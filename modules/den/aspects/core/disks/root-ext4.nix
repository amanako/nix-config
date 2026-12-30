{den, ...}: {
  den.aspects.core.disks.root-ext4 = {
    description = ''
      Ext4 root partition, for hosts that keep their root across reboots.
      Ext4 has no subvolumes or snapshots, so nothing can reset the root at
      boot: it can't be used with `core.impermanence`, and btrfs-only disk
      aspects such as `core.disks.swap` have nothing to attach to.
    '';

    includes = [den.aspects.core.disks.disko];

    diskoConfig.partitions.root = {
      size = "100%";
      content = {
        type = "filesystem";
        format = "ext4";
        mountpoint = "/";
        mountOptions = [
          "noatime"
        ];
      };
    };

    rootReset = {
      by = "core.disks.root-ext4";
      resets = false;
      reason = "an ext4 root has no subvolumes or snapshots to reset it from, so it would keep everything";
    };
  };
}
