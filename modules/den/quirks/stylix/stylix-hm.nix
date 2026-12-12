{lib, ...}: {
  den.quirks.stylixHMSettings = {
    description = ''
      Settings provided to stylix home-manager module. Contents are validated
      by stylix's own options once merged.
    '';

    type = lib.types.attrs;
  };
}
