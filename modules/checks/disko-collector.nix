# Tests for `core.disks.disko-collector`: how diskoConfig contributions fold
# into `disko.devices.disk.main`.
{
  lib,
  amanako,
  den,
  ...
}: {
  perSystem = {pkgs, ...}: let
    inherit (import ./_lib.nix {inherit lib pkgs;}) mkEvalTests throws;

    collector =
      (import ../den/aspects/core/disks/disko-collector.nix {inherit amanako den lib;})
      .den
      .aspects
      .core
      .disks
      .disko-collector
      .nixos;

    # A contribution as the quirk's type delivers it, defaults filled in.
    contribution = attrs:
      {
        partitions = {};
        subvolumes = {};
        luks = null;
      }
      // attrs;

    diskOf = contributions:
      (collector {
        host.settings.core.disks.disko-collector = {
          devicePath = "/dev/test";
          diskName = "probe";
        };
        diskoConfig = contributions;
      })
      .disko
      .devices
      .disk
      .main;

    partitionsOf = contributions: (diskOf contributions).content.partitions;

    base = contribution {
      partitions = {
        ESP.content.type = "filesystem";
        root.content.type = "btrfs";
      };
    };

    persist = contribution {
      subvolumes."/persist".mountpoint = "/persist";
    };

    luks = target:
      contribution {
        luks = {
          type = "luks";
          name = "crypt${target}";
          inherit target;
          settings = {};
        };
      };
  in {
    checks.disko-collector = mkEvalTests "disko-collector" {
      testDiskNameIsTheSetting = {
        expr = (diskOf [base]).name;
        expected = "probe";
      };

      testMergesPartitions = {
        expr = partitionsOf [base] |> lib.attrNames;
        expected = ["ESP" "root"];
      };

      testInjectsSubvolumesIntoBtrfs = {
        expr = (partitionsOf [base persist]).root.content.subvolumes |> lib.attrNames;
        expected = ["/nix" "/persist" "/root"];
      };

      testAppliesDefaultMountOptions = {
        expr = (partitionsOf [base persist]).root.content.subvolumes."/persist".mountOptions;
        expected = ["compress=zstd" "noatime"];
      };

      testLeavesNonBtrfsAlone = {
        expr = (partitionsOf [base persist]).ESP.content ? subvolumes;
        expected = false;
      };

      testWrapsLuksTarget = {
        expr = let
          root = (partitionsOf [base persist (luks "root")]).root.content;
        in {
          inherit (root) type name;
          inner = root.content.type;
          subvolumes = lib.attrNames root.content.subvolumes;
        };
        expected = {
          type = "luks";
          name = "cryptroot";
          inner = "btrfs";
          subvolumes = ["/nix" "/persist" "/root"];
        };
      };

      testRejectsDisagreeingPartitions = {
        expr = throws (partitionsOf [base (contribution {partitions.root.content.type = "filesystem";})]);
        expected = true;
      };

      testRejectsDisagreeingSubvolumes = {
        expr = throws (partitionsOf [base persist (contribution {subvolumes."/persist".mountpoint = "/other";})]);
        expected = true;
      };

      testRejectsDisagreeingMountOptions = {
        expr = throws (partitionsOf [
          base
          (contribution {subvolumes."/persist".mountOptions = ["noatime"];})
          (contribution {subvolumes."/persist".mountOptions = ["nodatacow"];})
        ]);
        expected = true;
      };

      testAcceptsEqualAndCompletingContributions = {
        expr =
          (partitionsOf [
            base
            persist
            persist
            (contribution {subvolumes."/persist".mountOptions = ["noatime"];})
          ])
          .root
          .content
          .subvolumes
          ."/persist";
        expected = {
          mountpoint = "/persist";
          mountOptions = ["noatime"];
        };
      };

      testBuiltInSubvolumesCanBeOverridden = {
        expr = (partitionsOf [base (contribution {subvolumes."/nix".mountpoint = "/other";})]).root.content.subvolumes."/nix".mountpoint;
        expected = "/other";
      };

      testRejectsSecondLuks = {
        expr = throws (partitionsOf [base (luks "root") (luks "ESP")]);
        expected = true;
      };
    };
  };
}
