{
  inputs,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  flake-file.inputs.passenger.url = "github:IRefactoredThat/passenger";

  den.aspects.dev.editors.passenger = {
    description = ''
      Passenger, an IDE for C# and .NET, with the .NET SDK it builds and runs projects with.
    '';

    userSettings = {
      dotnetSdk = mkOption {
        type = types.functionTo (types.nullOr types.package);
        default = pkgs: pkgs.dotnet-sdk_11;
        defaultText = lib.literalExpression "pkgs: pkgs.dotnet-sdk_11";
        example = lib.literalExpression "pkgs: pkgs.dotnetCorePackages.combinePackages [ pkgs.dotnet-sdk_10 pkgs.dotnet-sdk_11 ]";
        description = "Function taking nixpkgs and returning the .NET SDK to use. Returning `null` leaves Passenger to find one on the login shell's `PATH`.";
      };

      environment = mkOption {
        type = types.functionTo (types.attrsOf (types.either types.package types.str));
        default = _: {};
        defaultText = lib.literalExpression "_: {}";
        example = lib.literalExpression "pkgs: { JAVA_HOME = pkgs.jdk17_headless; }";
        description = "Function taking nixpkgs and returning variables for Passenger and everything it runs, where the login shell sets none.";
      };

      settings = mkOption {
        type = types.attrsOf types.anything;
        default = {};
        example = {
          editorFontFamily = "JetBrains Mono";
          editorFontSize = 14;
          vimMode = true;
        };
        description = ''
          Passenger's `settings.json`: properties of its `AppSettings` in camelCase, enums by name.
          Takes precedence over anything derived from the other options. Keys left out take Passenger's defaults.
        '';
      };

      mutableSettings = mkOption {
        type = types.bool;
        default = false;
        example = true;
        description = ''
          Whether `settings.json` stays writable from Passenger, with the declared settings merged over it
          on each activation, instead of being a read-only link.
        '';
      };

      vimrc = mkOption {
        type = types.nullOr types.lines;
        default = null;
        example = "inoremap jk <Esc>";
        description = "Mappings for Vim mode, which itself is enabled through `settings.vimMode`.";
      };

      themes = mkOption {
        type = types.attrsOf (types.attrsOf types.anything);
        default = {};
        example = {
          "Dusk over Dracula" = {
            vscode = {
              id = "dracula-theme.theme-dracula";
              theme = "Dracula Theme";
            };
            tokens.ControlRadius = 0;
          };
        };
        description = ''
          Themes to offer in Passenger, by name, in its theme format (`docs/themes.md` in Passenger's repository).
          `format` and `name` are filled in. One laid over a VS Code theme by its Open VSX id is downloaded
          by Passenger when first used and kept offline afterwards.
        '';
      };

      theme = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "Dusk over Dracula";
        description = ''
          Name of the theme from `themes` to use. `null` leaves Passenger's own.
          Themes from elsewhere are chosen with `settings.look` instead.
        '';
      };
    };

    hm = {
      user,
      pkgs,
      lib,
      ...
    }: let
      cfg = user.settings.dev.editors.passenger;

      json = pkgs.formats.json {};

      # A folder Passenger reads as a theme source. Passenger keeps its own copy of a
      # chosen theme per source, so a changed theme is picked up through the new store path.
      themeSource = let
        files =
          cfg.themes
          |> lib.attrNames
          |> lib.imap0 (index: name: {
            path = "theme-${toString index}.json";
            source = json.generate "passenger-theme.json" ({
                format = 1;
                inherit name;
              }
              // cfg.themes.${name});
          });
        index = json.generate "passenger-themes.json" {
          format = 1;
          themes = map (file: file.path) files;
        };
      in
        pkgs.runCommandLocal "passenger-themes" {} ''
          mkdir $out
          cp ${index} $out/passenger-themes.json
          ${lib.concatMapStringsSep "\n" (file: "cp ${file.source} $out/${file.path}") files}
        '';

      derivedSettings =
        lib.optionalAttrs (cfg.themes != {}) {
          themeSources = ["${themeSource}"];
        }
        // lib.optionalAttrs (cfg.theme != null) {
          look = {
            source = "${themeSource}";
            name = cfg.theme;
          };
        };

      settings = derivedSettings // cfg.settings;
    in {
      imports = [
        inputs.passenger.homeModules.default
      ];

      assertions = [
        {
          assertion = cfg.theme == null || cfg.themes ? ${cfg.theme};
          message = ''
            settings.dev.editors.passenger.theme is "${toString cfg.theme}", which is not declared in
            settings.dev.editors.passenger.themes.
          '';
        }
      ];

      programs.passenger = {
        enable = true;
        dotnetSdk = cfg.dotnetSdk pkgs;
        environment = cfg.environment pkgs;
        inherit
          (cfg)
          mutableSettings
          vimrc
          ;

        # Without a version Passenger runs its migrations over the file, which drop or flip some
        # values (e.g. an `editorFontSize` of 13). A mutable file carries its own version.
        settings =
          lib.optionalAttrs (settings != {} && !cfg.mutableSettings) {version = 6;}
          // settings;
      };
    };
  };
}
