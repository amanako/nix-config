{zen-browser, ...}: {
  zen-browser.sync.account = {
    description = ''
      Sync browsing data, spaces and all open tabs with other devices through a Mozilla account.
      Include it explicitly, neither `zen-browser._` nor `zen-browser.full` contains it.
      Data types which should never be synced are turned off in `zen-browser.settings`.
    '';

    includes = [zen-browser.entry];

    zenProfileSettings.settings = {
      "services.sync.engine.bookmarks" = true;
      "services.sync.engine.history" = true;
      "services.sync.engine.prefs" = true;
      "services.sync.engine.tabs" = true;
      "services.sync.engine.spaces" = true;
      # Sync regular tabs of each space too, not only pinned ones
      "zen.spaces-sync.normal-tabs" = true;
    };
  };
}
