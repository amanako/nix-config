{lib, ...}: {
  amanako.quirkKinds.niriSettings = "user";

  den.quirks.niriSettings = {
    description = ''
      Settings provided to `programs.niri.settings` attribute set of niri-flake.
      Contributions are deep-merged with `strictMerge`: lists are concatenated,
      and scalars (and a keybind's whole `action`) must agree, or a Home
      Manager assertion fails. A `lib.mkDefault` value yields to a plain one. Contents are validated by niri-flake's own
      option once collected.
    '';

    type = lib.types.attrs;
  };
}
