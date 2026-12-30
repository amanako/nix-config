{
  dms,
  inputs,
  ...
}: {
  # Pinned: unmaintained here; probes (modules/checks/probes.nix) validate this revision.
  flake-file.inputs.dms-plugin-registry.url = "github:AvengeMedia/dms-plugin-registry/a0ce41b66b4f5ae7790bd48aa506f74465684232";

  dms.plugins.general = {
    includes = [dms.entry];

    hm = {
      imports = [
        inputs.dms-plugin-registry.homeModules.default
      ];

      # Generally useful plugins
      programs.dank-material-shell.plugins = {
        dankHooks.enable = true;
        dankActions.enable = true;
      };
    };
  };
}
