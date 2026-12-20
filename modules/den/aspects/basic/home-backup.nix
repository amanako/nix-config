{
  den.aspects.basic.home-backup = {
    description = ''
      Opinionated: Skip rebuilding every time when overriding a file
      Take into consideration that with ephemeral setup this file will
      be wiped when rebooting.
    '';

    nixos = {
      host,
      lib,
      ...
    }:
      lib.optionalAttrs (host.users |> lib.attrValues |> lib.any (user: lib.elem "homeManager" user.classes)) {
        home-manager.backupFileExtension = "backup";
      };
  };
}
