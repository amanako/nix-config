{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.quirks.rootReset = {
    description = ''
      Whether the host's root is reset at boot, which `core.impermanence`
      needs. An aspect resetting it (a backend such as
      `core.impermanence.btrfs`, or a tmpfs root) reports `resets = true`; a
      layout that can't be reset (`core.disks.root-ext4`) reports `false` with
      its reason. `core.impermanence` wants exactly one resetting aspect and
      none that can't.
    '';

    type = types.submodule {
      options = {
        by = mkOption {
          type = types.str;
          example = "core.impermanence.btrfs";
          description = "The aspect reporting, named in failures.";
        };

        resets = mkOption {
          type = types.bool;
          description = "Whether the aspect resets the root at boot.";
        };

        reason = mkOption {
          type = types.nullOr types.str;
          default = null;
          example = "an ext4 root has no subvolumes or snapshots to reset it from";
          description = "Why the root can't be reset, shown when `resets` is false.";
        };
      };
    };
  };
}
