{lib, ...}: {
  amanako.quirkKinds.barProvider = "user";

  den.quirks.barProvider = {
    description = ''
      Name of the top-layer bar an aspect provides (e.g. "waybar", or a
      desktop shell's bar). Collected by `ui.bars.conflict-manager`, which
      warns when more than one is active.
    '';

    type = lib.types.str;
  };
}
