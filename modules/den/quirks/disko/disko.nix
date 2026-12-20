{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.diskoConfig = "host";

  den.quirks.diskoConfig = {
    description = ''
      Declarative disk partitioning using disko. Each contribution is an
      attribute set of any of `partitions`, `subvolumes` and `luks`, folded
      into `disko.devices.disk.main` by `core.disks.disko-collector`.
      Contributions that disagree on a partition or subvolume throw.
    '';

    type = types.submodule {
      options = {
        partitions = mkOption {
          type = types.attrsOf types.attrs;
          default = {};
          description = "GPT partitions of the main disk.";
        };

        subvolumes = mkOption {
          type = types.attrsOf types.attrs;
          default = {};
          description = "Btrfs subvolumes, injected into the btrfs root content.";
        };

        luks = mkOption {
          type = types.nullOr (types.submodule {
            options = {
              type = mkOption {
                type = types.enum ["luks"];
                default = "luks";
                description = "Disko content type of the luks layer.";
              };

              name = mkOption {
                type = types.str;
                example = "cryptroot";
                description = "Name of the LUKS mapping, visible under /dev/mapper.";
              };

              target = mkOption {
                type = types.str;
                example = "root";
                description = "Name of the GPT partition whose content is wrapped in luks.";
              };

              settings = mkOption {
                type = types.attrsOf types.anything;
                default = {};
                example = {allowDiscards = true;};
                description = "LUKS settings, as in `boot.initrd.luks.devices.<name>`.";
              };
            };
          });
          default = null;
          description = ''
            LUKS content wrapping the partition named by `target`. At most one
            contribution may set it; the collector throws on more.
          '';
        };
      };
    };
  };
}
