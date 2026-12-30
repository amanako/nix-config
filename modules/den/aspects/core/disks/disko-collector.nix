{
  amanako,
  den,
  lib,
  ...
}: {
  den.aspects.core.disks.disko-collector = {
    partOf = den.aspects.core.disks.disko;

    description = ''
      Assembles all diskoConfig quirk contributions into the final disko.devices config.
    '';

    nixos = {
      host,
      diskoConfig,
      ...
    }: let
      cfg = host.settings.core.disks.disko;

      # Aspects may complete or override (`lib.mkDefault`) each other's entries,
      # but not disagree on one: keeping either would format the disk differently
      # from what the other asked for. Lists (e.g. mount options) are kept whole.
      # Throws instead of asserting, for the same reason as `luksConfig` below.
      # Defaults is attrset important for subvolumes which set bare minimum for a
      # working NixOS installation: /root and /nix.
      merge = type: defaults: let
        merged =
          [defaults]
          ++ (diskoConfig |> map (item: item.${type}))
          |> amanako.lib.strictMerge {
            name = "diskoConfig.${type}";
            isLeaf = _path: builtins.isList;
          };
      in
        if merged.conflicts == []
        then merged.value
        else throw (merged.assertions |> lib.concatMapStringsSep "\n" (conflict: conflict.message));

      allParts = merge "partitions" {};
      luksContributions =
        diskoConfig
        |> lib.map (item: item.luks)
        |> lib.filter (luks: luks != null);
      # A throw rather than an assertion: `diskoScripts` reads
      # `disko.devices` directly, bypassing assertions, and silently dropping a
      # contribution there would format a partition without encryption.
      luksConfig =
        if lib.length luksContributions > 1
        then
          throw ''
            diskoConfig: ${toString (lib.length luksContributions)} aspects contribute `luks`
            (targets: ${luksContributions |> map (luks: luks.target) |> lib.concatStringsSep ", "}),
            but the main disk can only be wrapped once. Include a single luks aspect.
          ''
        else if luksContributions == []
        then null
        else lib.head luksContributions;

      defaultMountOptions = [
        "compress=zstd"
        "noatime"
      ];

      applyDefaults = subvol: {mountOptions = defaultMountOptions;} // subvol;

      # `mkDefault` allows another aspect change mountpoint if needed.
      subvolumes =
        merge "subvolumes" {
          "/root".mountpoint = lib.mkDefault "/";
          "/nix".mountpoint = lib.mkDefault "/nix";
        }
        |> lib.mapAttrs (_: applyDefaults);

      # Wrap the partition named by the luks contribution's `target` when the
      # luks aspect is included. Independent of the underlying filesystem type.
      wrapLuks = name: part:
        if luksConfig != null && name == luksConfig.target
        then
          part
          // {
            content =
              lib.removeAttrs luksConfig ["target"]
              // {
                inherit (part) content;
              };
          }
        else part;

      # Inject subvolumes into btrfs content. Non-btrfs content (ext4, zfs, ...)
      # is left untouched, so a luks-wrapped non-btrfs partition is safe.
      injectInto = content:
        if content.type or "" == "btrfs"
        then
          content
          // {
            inherit subvolumes;
          }
        else content;

      # Inject subvolumes into the btrfs content, seeing through the luks wrapper.
      injectSubvolumes = part:
        if part.content.type or "" == "btrfs"
        then
          part
          // {
            content = injectInto part.content;
          }
        else if part.content.type or "" == "luks"
        then
          part
          // {
            content =
              part.content
              // {
                content = injectInto part.content.content;
              };
          }
        else part;
    in {
      disko.devices.disk.main = {
        type = "disk";
        name = cfg.diskName;
        device = cfg.devicePath;
        content = {
          # GPT is defacto standard and is therefore prioritized over other legacy MBR tables.
          type = "gpt";
          partitions =
            allParts
            |> lib.mapAttrs (name: part: part |> wrapLuks name |> injectSubvolumes);
        };
      };
    };
  };
}
