{
  # See `amanako.lib.checkEntityKinds`. Its settings keys are in `settings.nix`.
  amanako.entityKinds.host = {
    classes = ["nixos"];
    receives = host: [host.class];
    sharedClasses = ["os"];
  };
}
