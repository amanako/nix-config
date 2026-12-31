{den, ...}: {
  den.aspects.core.disks.root-btrfs = {
    description = ''
      Btrfs root partition. Subvolumes are contributed by other aspects
      via the diskoConfig quirk and injected by the collector.
    '';

    includes = [den.aspects.core.disks.disko];

    nixos.disko.imageBuilder.extraRootModules = ["btrfs"];

    diskoConfig.partitions.root = {
      size = "100%";
      content = {
        type = "btrfs";
        extraArgs = [
          "-f"
        ];
      };
    };
  };
}
