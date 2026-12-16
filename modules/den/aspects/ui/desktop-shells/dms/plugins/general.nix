{inputs, ...}: {
  flake-file.inputs.dms-plugin-registry.url = "github:AvengeMedia/dms-plugin-registry";

  dms.plugins.general = {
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
