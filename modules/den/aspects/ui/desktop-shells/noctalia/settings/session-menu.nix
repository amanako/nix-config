{noctalia, ...}: {
  noctalia.settings.sessionMenu = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.shell.launcher.providers.session = {
      prefix = "session";
      global = true;
    };
  };
}
