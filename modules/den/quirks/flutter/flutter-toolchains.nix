{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  den.quirks.flutterToolchains = {
    description = "Extra targets for Flutter to build for, with what `flutter` needs to find their toolchains.";

    type = types.submodule {
      options = {
        targets = mkOption {
          type = types.listOf types.str;
          default = [];
          example = ["android"];
          description = "Platforms whose Flutter build files to install, as named by nixpkgs' `supportedTargetFlutterPlatforms`.";
        };

        wrapperArgs = mkOption {
          type = types.functionTo (types.listOf types.str);
          default = _: [];
          defaultText = lib.literalExpression "_: []";
          example = lib.literalExpression ''{pkgs, ...}: ["--set-default" "JAVA_HOME" pkgs.jdk21.home]'';
          description = "Function taking `{pkgs, user}` and returning `wrapProgram` arguments for `flutter`.";
        };
      };
    };
  };
}
