{
  den.aspects.yasu.personal-zen-search-engines = {
    description = ''
      Collection of yasu's additional custom search engines for usage in zen browser.
    '';

    zenSearchEngines = let
      weblioIcon = "/apps/com.github.ryonakano.louper.svg";
    in {
      "Weblio辞書" = {
        template = "https://www.weblio.jp/content/{searchTerms}";
        icon = weblioIcon;
        aliases = ["@wj"];
      };
    };
  };
}
