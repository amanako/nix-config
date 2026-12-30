{zen-browser, ...}: {
  zen-browser.search.dictionaries = {
    includes = [zen-browser.entry];

    zenSearchEngines = {
      "Merriam-Webster Dictionary" = {
        template = "https://www.merriam-webster.com/dictionary/{searchTerms}";
        icon = "/apps/org.gnome.Dictionary.svg";
        aliases = ["@mw"];
      };
    };
  };
}
