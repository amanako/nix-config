{lib, ...}: {
  amanako.quirkKinds.zenProfileSettings = "user";

  den.quirks.zenProfileSettings = {
    description = ''
      Settings to provide to user profile of zen-browser. Contributions are
      deep-merged with `strictMerge`: lists are concatenated and scalars must
      agree (a `lib.mkDefault` value yields to a plain one), or a Home Manager
      assertion fails. Contents are validated by
      `programs.zen-browser.profiles.<name>` once merged.
    '';

    type = lib.types.attrs;
  };
}
