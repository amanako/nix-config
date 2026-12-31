{
  den,
  lib,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;

  # Each scheme file has a `variant` node ("light" or "dark"), which both stylix
  # and the package variants support, so it maps directly to polarity.
  schemeOf = pkgs: name: let
    file = "${pkgs.base16-schemes}/share/themes/${name}.yaml";
  in {
    base16Scheme = file;
    polarity =
      file
      |> builtins.readFile
      |> builtins.match ".*variant: \"(light|dark)\".*"
      |> lib.head;
  };
in {
  den.aspects.extra.stylix.base-settings = {
    description = ''
      Base stylix theming defaults: the host's theme, fonts and icon pack, which
      its users follow, and a user's own monospace font and optional theme.
    '';

    includes = [den.aspects.extra.stylix];

    hostSettings = {
      theme = mkOption {
        type = types.str;
        default = "gruvbox-material-dark-soft";
        example = "catppuccin-mocha";
        description = "Base16 scheme slug from `pkgs.base16-schemes` used for system-wide Stylix theming.";
      };

      icons = mkOption {
        type = types.submodule {
          options = {
            package = mkOption {
              type = types.functionTo types.package;
              example = lib.literalExpression "pkgs: pkgs.kdePackages.breeze-icons";
              description = ''
                Function taking nixpkgs and returning the icon theme package.
              '';
            };

            dark = mkOption {
              type = types.str;
              description = "Dark icon theme name.";
            };

            light = mkOption {
              type = types.str;
              description = "Light icon theme name.";
            };
          };
        };

        default = {
          package = pkgs: pkgs.papirus-icon-theme;
          dark = "Papirus-Dark";
          light = "Papirus-Light";
        };

        defaultText = lib.literalExpression ''
          {
            package = pkgs: pkgs.papirus-icon-theme;
            dark = "Papirus-Dark";
            light = "Papirus-Light";
          }
        '';

        description = ''
          Icon theme configuration. Defaults to Papirus.
        '';
      };
    };

    userSettings = {
      theme = mkOption {
        type = types.nullOr types.str;
        default = null;
        example = "catppuccin-mocha";
        description = "Base16 scheme slug from `pkgs.base16-schemes` overriding the host's theme for this user. Unset follows the host's theme.";
      };
    };

    # Stylix's gtksourceview target patches gtksourceview itself via a local
    # override, which changes its derivation and forces rebuilds of every package
    # that depends on it (e.g. inkscape) instead of using the binary cache. NixOS
    # and Home Manager each apply their own overlay, so it is disabled in both.
    stylixNixOSSettings.targets.gtksourceview.enable = false;

    stylixHMSettings.targets = {
      # See `stylixNixOSSettings` above.
      gtksourceview.enable = false;
      # Fixes E79 spam error on nixvim startup due to broken variable expanding.
      # Reference commit: fix(nixvim): remove constant E79 error on startup + QOL.
      kde.enable = false;
      # Stylix's river target still writes `wayland.windowManager.river`, which
      # Home Manager renamed to `river-classic`, so every user got a rename
      # warning. Nothing here uses river. Drop this once stylix follows.
      river.enable = false;
    };

    nixos = {
      pkgs,
      config,
      host,
      ...
    }: let
      cfg = host.settings.extra.stylix.base-settings;
    in {
      stylix =
        schemeOf pkgs cfg.theme
        // {
          opacity = {
            applications = 0.87;
            desktop = 0.85;
            popups = 0.86;
            terminal = 0.85;
          };

          icons = {
            enable = true;
            package = cfg.icons.package pkgs;
            dark = cfg.icons.dark;
            light = cfg.icons.light;
          };

          fonts = {
            sansSerif = {
              package = pkgs.inter;
              name = "Inter";
            };
            serif = config.stylix.fonts.sansSerif;
            emoji = {
              package = pkgs.twemoji-color-font;
              name = "Twemoji";
            };
          };
        };
    };

    # The rest follows the host (stylix's `followSystem`).
    hm = {
      user,
      pkgs,
      ...
    }: let
      inherit (user.preferences) monofont;
      cfg = user.settings.extra.stylix.base-settings;
    in {
      stylix = lib.mkMerge [
        {
          fonts.monospace = {
            inherit (monofont) name;
            package = lib.attrByPath (lib.splitString "." monofont.package) null pkgs;
          };
        }
        (lib.optionalAttrs (cfg.theme != null) (schemeOf pkgs cfg.theme))
      ];
    };
  };
}
