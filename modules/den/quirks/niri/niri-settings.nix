{lib, ...}: {
  den.quirks.niriSettings = {
    description = ''
      Settings provided to `programs.niri.settings` attribute set of niri-flake.
      Contents are validated by niri-flake's own option once collected.
    '';

    type = lib.types.attrs;
  };
}
