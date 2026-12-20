{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  options.amanako.quirkKinds = mkOption {
    type = types.attrsOf (types.enum ["host" "user"]);
    default = {};
    example = {persistHost = "host";};
    description = ''
      The entity kind whose scope a quirk is collected in. Every quirk needs
      one, set next to its declaration.
    '';
  };
}
