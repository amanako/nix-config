{noctalia, ...}: {
  noctalia.settings.nightlight = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.nightlight = {
      enabled = true;
      force = false;
      temperature_day = 6000;
      temperature_night = 2700;
    };
  };
}
