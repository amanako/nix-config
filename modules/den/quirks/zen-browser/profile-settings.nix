{lib, ...}: {
  den.quirks.zenProfileSettings = {
    description = ''
      Settings to provide to user profile of zen-browser. Contents are
      validated by `programs.zen-browser.profiles.<name>` once folded.
    '';

    type = lib.types.attrs;
  };
}
