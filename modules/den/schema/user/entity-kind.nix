{lib, ...}: {
  # See `amanako.lib.checkEntityKinds`. Its settings keys are in `settings.nix`.
  amanako.entityKinds.user = {
    classes = ["homeManager" "hm"];
    # `hm` is this flake's shorthand for `homeManager`.
    receives = user: user.classes ++ lib.optional (lib.elem "homeManager" user.classes) "hm";
    sharedClasses = ["user"];
  };
}
