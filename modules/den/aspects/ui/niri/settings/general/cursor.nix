{
  lib,
  niri,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  niri.cursor = {
    description = "Cursor of niri: its theme, size and when it hides.";

    includes = [niri.entry];

    userSettings = {
      name = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "Adwaita";
        description = ''
          Cursor theme name used by niri and the `XCURSOR_THEME` session variable.
          When null, niri's default cursor is used and no cursor package is installed.
          Set together with `package`.
        '';
      };

      package = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "adwaita-icon-theme";
        description = ''
          Nixpkgs package name providing `name`, resolved as `pkgs.''${package}`.
          A package name and not a derivation because `pkgs` is not in scope in entries.
          Set together with `name`.
        '';
      };
    };

    hm = {
      user,
      pkgs,
      lib,
      ...
    }: let
      inherit (user.settings.niri.cursor) name package;

      cursorThemePackage =
        lib.attrByPath
        (lib.splitString "." package)
        (throw "no package named \"${package}\" in nixpkgs (cursor package)")
        pkgs;
    in {
      assertions = [
        {
          assertion = (name == null) == (package == null);
          message = "niri.cursor: set `name` and `package` together, or neither.";
        }
      ];

      home.packages = lib.optionals (name != null && package != null) [
        cursorThemePackage
      ];
    };

    niriSettings = {
      user,
      lib,
      ...
    }: let
      inherit (user.settings.niri.cursor) name;
    in {
      # Defaults, so desktop shells can set their own.
      cursor = lib.mkDefault (
        {
          hide-after-inactive-ms = 3000;
          hide-when-typing = true;
          size = 42;
        }
        // lib.optionalAttrs (name != null) {
          theme = name;
        }
      );
    };
  };
}
