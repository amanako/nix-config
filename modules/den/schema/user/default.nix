{
  den,
  lib,
  ...
}: {
  den.schema.user = {
    includes = [
      den.batteries.define-user
      den.policies.hm-shorthand
      (
        {user}:
          if user.isPrimaryUser
          then den.batteries.primary-user
          else {}
      )
      den.aspects.dev.shells
      # These only have Home Manager content.
      (
        {user}:
          lib.optionalAttrs (lib.elem "homeManager" user.classes) {
            includes = [
              den.aspects.basic.conflicts-collector
              den.aspects.basic.channel-user-collector
              den.aspects.basic.preferences-installer
            ];
          }
      )
    ];

    classes = lib.mkDefault ["homeManager"];
  };
}
