{lib, ...}: {
  amanako.quirkKinds.stylixHMSettings = "user";

  den.quirks.stylixHMSettings = {
    description = ''
      Settings provided to stylix home-manager module. Contributions are
      merged with `lib.mkMerge`, so stylix's typed options decide: lists are
      concatenated and conflicting scalar definitions fail evaluation unless
      a priority (`lib.mkDefault`, `lib.mkForce`) settles them.
    '';

    type = lib.types.attrs;
  };
}
