{lib, ...}: {
  amanako.quirkKinds.launcherProvider = "user";

  den.quirks.launcherProvider = {
    description = ''
      Name of the launcher an aspect provides (e.g. "vicinae", or a desktop
      shell whose launcher claims the compositor keybind). Collected by
      `ui.launchers.conflict-manager`, which asserts at most one is active.
    '';

    type = lib.types.str;
  };
}
