# `just migrate`: copies declared persistence paths into place, first checking
# the disks and creating the btrfs subvolumes the host declares, if any.
{
  inputs,
  lib,
  ...
}: {
  perSystem = {pkgs, ...}: let
    createSubvolume = pkgs.writeShellApplication {
      name = "create-subvolume";
      text = builtins.readFile ../../scripts/persist-migrate/create-subvolume.sh;
    };

    checkDisks = pkgs.writeShellApplication {
      name = "check-disks";
      text = builtins.readFile ../../scripts/persist-migrate/check-disks.sh;
    };

    persistMigrate = pkgs.writeShellApplication {
      name = "persist-migrate";
      runtimeInputs = with pkgs; [bash coreutils rsync nix jq systemd];
      runtimeEnv = {
        FLAKE = "${inputs.self}";
        CHECK_DISKS = lib.getExe checkDisks;
        CREATE_SUBVOLUME = lib.getExe createSubvolume;
      };
      text = builtins.readFile ../../scripts/persist-migrate/persist-migrate.sh;
    };
  in {
    apps.persist-migrate = {
      type = "app";
      program = lib.getExe persistMigrate;
      meta.description = ''
        Copy persisted state of a host into its persistent storage,
        aimed at hosts willing to move to impermanence without the need to reformat filesystem.
      '';
    };
  };
}
