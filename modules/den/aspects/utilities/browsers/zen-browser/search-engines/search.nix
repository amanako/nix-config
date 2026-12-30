{zen-browser, ...}: {
  zen-browser.search = {
    includes = [zen-browser.entry];

    zenProfileSettings.search = {
      force = true;
      default = "ddg";
      privateDefault = "ddg";
    };
  };
}
