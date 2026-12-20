{lib, ...}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  amanako.quirkKinds.zenSearchEngines = "user";

  den.quirks.zenSearchEngines = {
    description = ''
      Search engines built by zen profile settings collector.
      They should be made an attribute named after engine with the following:

      Template: string - pattern used to search the engine: must contain {searchTerms} string which is substituted with query when searching with the engine
      icon: path relative to papirus icon base path, prefixed with / - icon to be used for the search engine - inspect path in repl to get exact nix store path to search
        iconBasePath = "''${pkgs.papirus-icon-theme}/share/icons/Papirus/''${iconSize}x''${iconSize}";

      aliases: list - all aliases that can by typed to start the engine - each list item should start with @, followed by a letter or digit,
        and then optionally hyphen separated letters/digits.
    '';

    type = types.attrsOf (types.submodule {
      options = {
        template = mkOption {
          type = types.strMatching "https?://.*[{]searchTerms[}].*";
          example = "https://example.com/search?q={searchTerms}";
          description = ''Search URL used by the search engine containing string "{searchTerms}."'';
        };
        icon = mkOption {
          type = types.nullOr (types.strMatching "/.*");
          default = null;
          description = "Icon path relative to the icon theme's size directory. Starts with a backslash";
        };
        aliases = mkOption {
          type = types.listOf (types.strMatching "@[0-9a-z](-?[0-9a-z])*");
          default = [];
          description = "List of keywords that select this engine. Keyword takes this shape: starting with @, lower letters/digits followed by a one or more hyphens/digits/letters.";
        };
      };
    });
  };
}
