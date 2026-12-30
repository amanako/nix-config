{zen-browser, ...}: {
  zen-browser.settings = {
    includes = [zen-browser.entry];

    # reference: about:config in zen
    # some of my findings for clean fuss-free experience

    zenProfileSettings = {lib, ...}: {
      settings = let
        urlbarDontSuggestList = [
          "addons"
          "amp"
          "calculator"
          "clipboard"
          "history"
          "mdn"
          "openpage"
          "pocket"
          "quickactions"
          "realtimeoptin"
          "recentsearches"
          "searches"
          "sports"
          "trending"
          "weather"
        ];

        urlbarDontSuggestPreferences =
          urlbarDontSuggestList
          |> lib.foldl' (
            acc: name: acc // {"browser.urlbar.suggest.${name}" = false;}
          ) {};
      in
        urlbarDontSuggestPreferences
        // {
          "browser.warnonclose" = false;
          "browser.warnonquit" = false;
          "browser.url.quicksuggest.enabled" = false;
          "browser.url.quicksuggest.online.enabled" = false;
          # Kept out of sync even when signed in, see `zen-browser.sync.account` for the rest
          "services.sync.engine.addons" = false;
          "services.sync.engine.addresses" = false;
          "services.sync.engine.creditcards" = false;
          "services.sync.engine.passwords" = false;
          # Automatically enable newly installed extensions
          "extensions.autoDisableScopes" = 0;

          # Without window sync zen restores spaces from firefox's own session and
          # ignores `zen-sessions.jsonlz4`, so declared spaces are never applied
          # nor removed. Only pinned tabs are shared between windows.
          "zen.window-sync.enabled" = true;
          "zen.window-sync.sync-only-pinned-tabs" = true;
          "zen.welcome-screen.seen" = true;

          # Force workspace containers
          "zen.workspaces.force-container-workspace" = true;
        };
    };
  };
}
