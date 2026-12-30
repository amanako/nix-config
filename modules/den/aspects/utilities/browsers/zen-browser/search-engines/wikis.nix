{zen-browser, ...}: {
  zen-browser.search.wikis = {
    description = ''
      Collection of search engines for reasearching of various technical/linux
      related stuff across extensive wikis for usage in zen browser.
    '';

    includes = [zen-browser.entry];

    zenSearchEngines = let
      nixosWikiIcon = "/apps/stock_help.svg";
      nixosWikiUnofficialIcon = "/apps/org.zim_wiki.Zim.svg";
      archIcon = "/apps/distributor-logo-archlinux.svg";
    in {
      "Official NixOS Wiki" = {
        template = "https://wiki.nixos.org/w/index.php?search={searchTerms}&title=Special%3ASearch&wprov=acrw1_-1";
        icon = nixosWikiIcon;
        aliases = ["@nw"];
      };

      "Unofficial NixOS Wiki" = {
        template = "https://nixos.wiki/index.php?search={searchTerms}&go=Go";
        icon = nixosWikiUnofficialIcon;
        aliases = ["@nwun"];
      };

      "Arch Wiki" = {
        template = "https://wiki.archlinux.org/index.php?search={searchTerms}&title=Special%3ASearch";
        icon = archIcon;
        aliases = ["@aw"];
      };
    };
  };
}
