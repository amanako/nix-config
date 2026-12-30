{zen-browser, ...}: {
  zen-browser.search.nix = {
    description = ''
      Collection of search engines for nix or nixos related information on packages, options, functions and so on.
    '';

    includes = [zen-browser.entry];

    zenSearchEngines = {
      "Nix Packages" = {
        template = "https://search.nixos.org/packages?channel=unstable&query={searchTerms}";
        icon = "/mimetypes/application-x-alpm-package.svg";
        aliases = ["@np"];
      };

      "My NixOS" = {
        template = "https://mynixos.com/search?q={searchTerms}";
        aliases = ["@nx"];
      };

      # Nix function reference
      "Noogle" = {
        template = "https://noogle.dev/q?term={searchTerms}";
        icon = "/apps/activity-log-manager.svg";
        aliases = ["@ng"];
      };

      # Alternative to nix-pkgs
      "Nix Search" = {
        template = "https://nixsearch.thekoppe.com/?q={searchTerms}";
        aliases = ["@ns"];
      };
    };
  };
}
