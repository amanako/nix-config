{
  den,
  inputs,
  lib,
  ...
}: let
  getDiskoCfg = hostname:
    inputs.self.nixosConfigurations.${hostname}.config.disko.devices or {};

  # Recursively drop `_`-prefixed keys from the disko devices config. Aspects use
  # `_`-named attrs for internal/metadata helpers (e.g. `_priority`), which disko
  # would reject if serialized into the generated disko config file.
  stripInternals = value:
    if lib.isAttrs value
    then
      value
      |> lib.filterAttrs (name: _: !lib.hasPrefix "_" name)
      |> lib.mapAttrs (_: stripInternals)
    else value;

  # Disko config is just serialized partition data, independent of the target
  # arch, so generate a disko package for every host regardless of which arch
  # the package is evaluated for.
  allHosts =
    den.hosts
    |> lib.concatMapAttrs (_arch: hosts: hosts);
in {
  perSystem = {pkgs, ...}: {
    legacyPackages.diskoScripts =
      allHosts
      |> lib.filterAttrs (hostname: _: (hostname |> getDiskoCfg) != {})
      |> lib.mapAttrs' (hostname: _: let
        devices = hostname |> getDiskoCfg;

        diskoScript =
          inputs.disko.lib._cliDestroyFormatMount {
            disko.devices = devices |> stripInternals;
          }
          pkgs;
      in {
        name = hostname;

        value = pkgs.writeShellApplication {
          name = "${hostname}-disko-script";
          text = ''
            script="${diskoScript}/bin/disko-destroy-format-mount"

            printf 'Prepared disko script for ${hostname}: %s\n' "$script" >&2

            dry_run=0
            for arg in "$@"; do
              [[ $arg == --dry-run ]] && dry_run=1
            done

            if ((dry_run)); then
              printf '%s\n' "$script"
              exit 0
            fi

            if ((EUID != 0)); then
              # The sudo binary in the Nix store is not setuid, so a plain
              # `sudo` from PATH may point at that broken copy. Prefer the
              # host's setuid wrapper.
              sudo_bin=$(command -v sudo || true)
              if [[ -z $sudo_bin || ! -u $sudo_bin ]]; then
                for candidate in /run/wrappers/bin/sudo /usr/bin/sudo; do
                  if [[ -u $candidate ]]; then
                    sudo_bin=$candidate
                    break
                  fi
                done
              fi

              if [[ -z $sudo_bin || ! -u $sudo_bin ]]; then
                printf 'error: no setuid sudo found; run this command as root\n' >&2
                exit 1
              fi

              exec "$sudo_bin" "$script" "$@"
            fi

            exec "$script" "$@"
          '';
        };
      });
  };
}
