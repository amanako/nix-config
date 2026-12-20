{lib, ...}: {
  amanako.quirkKinds.stylixNixOSSettings = "host";

  den.quirks.stylixNixOSSettings = {
    description = ''
      Settings provided to stylix nixos module. Contributions are merged with
      `lib.mkMerge`, so stylix's typed options decide: lists are concatenated
      and conflicting scalar definitions fail evaluation unless a priority
      (`lib.mkDefault`, `lib.mkForce`) settles them.
    '';

    type = lib.types.attrs;
  };
}
