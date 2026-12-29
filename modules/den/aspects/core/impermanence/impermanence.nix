{
  den,
  lib,
  inputs,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  flake-file.inputs.impermanence.url = "github:nix-community/impermanence";

  den.aspects.core.impermanence = {
    description = "Filesystem state management for NixOS: selective persistence on a root that a backend (`core.impermanence.<filesystem>`) resets at every boot.";

    hostSettings = {host, ...}: {
      persistenceDir = mkOption {
        type = types.nullOr types.path;
        default = "/nix/persist/system";
        example = "/persist";
        description = "Directory for impermanence persistent storage.";
      };

      mountHomeDir = mkOption {
        type = types.bool;
        default =
          host.users
          |> lib.attrValues
          |> builtins.any (_: true);
        example = false;
        description = ''
          Whether to mount `/home` directory as persistent, for users of the host.
          A safe option for ones who don't like to experiment too much.
          Defaults to true if host has at least one user.
          Note that for this option to work `/home` must be an existing mountpoint marked as neededForBoot,
          which is done automatically when `den.aspects.core.impermanence` aspect is included and this option is set to true.
        '';
      };
    };

    includes = [
      den.aspects.core.impermanence.persist-host-collector
    ];

    provides.to-users.includes = [
      den.aspects.core.impermanence.persist-user-collector
    ];

    diskoConfig = {host, ...}: let
      cfg = host.settings.core.impermanence;
    in {
      subvolumes =
        {
          "${cfg.persistenceDir}".mountpoint = cfg.persistenceDir;
        }
        // lib.optionalAttrs cfg.mountHomeDir {
          "/home".mountpoint = "/home";
        };
    };

    persistHost = {
      directories = [
        # Without this dir all users/groups without specified
        # uids/gids will have them reassigned on reboot.
        "/var/lib/nixos"

        # Popup lecturing on sudo usage
        "/var/db/sudo/lectured"

        # Time stamps for systemd tasks which should help with remembering timers countdown
        "/var/lib/systemd/timers"
      ];

      files = [
        # Fix wpa/network errors
        "/etc/machine-id"
      ];
    };

    nixos = {
      host,
      lib,
      rootReset,
      ...
    }: let
      cfg = host.settings.core.impermanence;

      resetting = rootReset |> lib.filter (entry: entry.resets);
      blocking = rootReset |> lib.filter (entry: !entry.resets);
      named = entries: entries |> map (entry: "`${entry.by}`") |> lib.concatStringsSep ", ";

      # Gate the neededForBoot markers on a usable root, so a host without
      # one fails the assertions below instead of nixpkgs' fileSystems check.
      rootResets = blocking == [] && lib.length resetting == 1;
    in {
      assertions =
        (blocking
          |> map (entry: {
            assertion = false;
            message = ''
              core.impermanence: ${entry.by} can't reset the root at boot${
                lib.optionalString (entry.reason != null) ": ${entry.reason}"
              }.
              Either include a compatible system or remove core.impermanence from included aspects.
            '';
          }))
        ++ [
          {
            assertion = blocking != [] || resetting != [];
            message = ''
              core.impermanence: nothing resets the root at boot, so nothing
              would be impermanent. Include a backend for the root's filesystem
              (`den.aspects.core.impermanence.<filesystem>`).
            '';
          }
          {
            assertion = lib.length resetting <= 1;
            message = ''
              core.impermanence: ${named resetting} each reset the root at
              boot. Include only one.
            '';
          }
        ];

      imports = [
        inputs.impermanence.nixosModules.impermanence
      ];
      fileSystems =
        lib.optionalAttrs rootResets {
          "${cfg.persistenceDir}".neededForBoot = true;
        }
        // lib.optionalAttrs (rootResets && cfg.mountHomeDir) {
          "/home".neededForBoot = true;
        };

      environment.persistence.${cfg.persistenceDir}.hideMounts = true;
    };
  };
}
