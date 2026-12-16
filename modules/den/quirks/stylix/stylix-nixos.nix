{lib, ...}: {
  den.quirks.stylixNixOSSettings = {
    description = ''
      Settings provided to stylix nixos module. Contents are validated by
      stylix's own options once merged.
    '';

    type = lib.types.attrs;
  };
}
