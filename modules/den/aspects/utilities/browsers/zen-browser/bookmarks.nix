{zen-browser, ...}: {
  zen-browser.bookmarks = {
    includes = [zen-browser.entry];

    zenProfileSettings.bookmarks = {
      settings = [];
    };
  };
}
