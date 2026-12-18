# Builds every real user's niri config, which niri-flake runs through
# `niri validate`. Evaluation accepts any settings of the right type, so a
# collector can corrupt a value (e.g. drop a number from an animation curve)
# without any other check noticing before the system is built.
{
  den,
  inputs,
  lib,
  ...
}: {
  perSystem = {
    pkgs,
    system,
    ...
  }: let
    configsOf = host:
      inputs.self.nixosConfigurations.${host}.config.home-manager.users or {}
      |> lib.mapAttrsToList (user: home: {
        name = "${user}@${host}.kdl";
        path = home.xdg.configFile.niri-config.source or null;
      })
      |> lib.filter (entry: entry.path != null);
  in {
    checks.niri-config =
      den.hosts.${system} or {}
      |> lib.attrNames
      |> lib.concatMap configsOf
      |> pkgs.linkFarm "niri-config";
  };
}
