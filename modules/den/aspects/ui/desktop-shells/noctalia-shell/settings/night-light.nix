{noctalia-shell, ...}: {
  noctalia-shell.settings.nightLight = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.nightLight = {
      enabled = true;
      forced = false;
      autoSchedule = true;
      nightTemp = "3500";
      dayTemp = "6000";
      manualSunrise = "06:30";
      manualSunset = "18:30";
    };
  };
}
