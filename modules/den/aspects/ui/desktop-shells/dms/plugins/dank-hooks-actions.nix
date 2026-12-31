{dms, ...}: {
  dms.plugins.dank-hooks-actions = {
    description = "The DankHooks and DankActions plugins.";

    includes = [dms.plugins.registry];

    hm.programs.dank-material-shell.plugins = {
      dankHooks.enable = true;
      dankActions.enable = true;
    };
  };
}
