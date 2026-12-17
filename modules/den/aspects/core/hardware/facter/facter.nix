{
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.aspects.core.hardware.facter = {
    description = ''
      Read this host's nixos-facter hardware report, so hardware settings that
      would otherwise be looked up by hand (`core.hardware.gpus`,
      `core.hardware.deviceType`) default to what the report found. Values
      set in the host entry still win, and without this aspect (or a report)
      those settings keep their plain defaults.

      Generate a report with `sudo just facter <host>`. Including
      `core.hardware.facter.modules` also hands it to nixpkgs' own facter
      modules.
    '';

    hostSettings = {host, ...}: {
      reportPath = let
        # From the flake root, so moving this file can't break it.
        conventional = "${inputs.self}/assets/hosts/${host.name}/facter.json";
      in
        mkOption {
          type = types.nullOr types.path;
          default =
            if builtins.pathExists conventional
            then conventional
            else null;
          defaultText = "assets/hosts/<host>/facter.json, if it exists";
          description = "nixos-facter report of this host. `null` reads no report.";
        };

      report = mkOption {
        type = types.attrsOf types.anything;
        default = let
          inherit (host.settings.core.hardware.facter) reportPath;
        in
          if reportPath == null
          then {}
          else lib.importJSON reportPath;
        defaultText = "the parsed `reportPath`, or {}";
        description = "The parsed report. Set it directly to test against a report without a file.";
      };
    };
  };
}
