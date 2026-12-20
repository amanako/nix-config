{
  config,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  options.amanako.quirkKinds = mkOption {
    type = types.attrsOf (types.nonEmptyListOf (types.enum (lib.attrNames config.amanako.entityKinds)));
    default = {};
    example = {sshPeers = ["host"];};
    description = ''
      The entity kinds whose aspects contribute to a quirk. Inferred from the
      class lambdas reading the quirk, so only needed when these run for another
      kind of entity than the one contributing.
    '';
  };
}
