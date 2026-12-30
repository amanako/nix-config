{noctalia-shell, ...}: {
  noctalia-shell.settings.calendar = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.calendar = {
      cards = [
        {
          enabled = true;
          id = "calendar-header-card";
        }
        {
          enabled = true;
          id = "calendar-month-card";
        }
        {
          enabled = true;
          id = "weather-card";
        }
      ];
    };
  };
}
