{noctalia, ...}: {
  noctalia.settings.appLauncher = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.shell = {
      clipboard_auto_paste = "auto";
      clipboard_history_max_entries = 100;

      launcher = {
        categories = true;
        show_icons = true;
        compact = false;
        app_grid = false;
        sort_by_usage = false;
        pinned = [];
        provider_prefix = "/";
      };
    };
  };
}
