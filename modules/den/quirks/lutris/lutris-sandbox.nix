{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;

  injection = types.functionTo (types.listOf types.package);
in {
  amanako.quirkKinds.lutrisSandbox = "user";

  den.quirks.lutrisSandbox = {
    description = ''
      Packages and libraries injected into Lutris' bubblewrap FHS sandbox.

      Each contribution may provide `packages` and/or `libraries`, where every
      entry is a function from the sandbox package set to a list of packages.
      The base Lutris aspect collects them into a single overridden derivation.
    '';

    type = types.submodule {
      options = {
        packages = mkOption {
          type = types.listOf injection;
          default = [];
          description = "Functions from the sandbox package set to extra packages.";
        };

        libraries = mkOption {
          type = types.listOf injection;
          default = [];
          description = "Functions from the sandbox package set to extra libraries.";
        };
      };
    };
  };
}
