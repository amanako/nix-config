{inputs, ...}: {
  perSystem = {pkgs, ...}: let
    mkApp = name: backend:
      pkgs.writeShellApplication {
        inherit name;
        runtimeInputs = with pkgs; [bash coreutils rsync nix jq systemd];
        text = import ./_persist-migrate-script.nix {
          inherit name backend;
          inherit (inputs) self;
        };
      };
  in {
    # Generic copier: only moves declared persistence paths into place.
    apps.persist-migrate = {
      type = "app";
      program = "${mkApp "persist-migrate" {}}/bin/persist-migrate";
    };

    # btrfs variant: also ensures subvolumes declared in fileSystems exist.
    apps.persist-migrate-btrfs = {
      type = "app";
      program = "${mkApp "persist-migrate-btrfs" (
        import ./_persist-migrate-btrfs-backend.nix {
          inherit (inputs) self;
          name = "persist-migrate-btrfs";
        }
      )}/bin/persist-migrate-btrfs";
    };
  };
}
