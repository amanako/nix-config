{noctalia-shell, ...}: {
  noctalia-shell.settings.location = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.location = {
      weatherEnabled = true;
      weatherShowEffects = true;
      weatherTaliaMascotAlways = false;
      useFahrenheit = false;
      use12hourFormat = false;
      showWeekNumberInCalendar = false;
      showCalendarEvents = true;
      showCalendarWeather = true;
      analogClockInCalendar = false;
      hidedeWeatherTimezone = false;
      hideWeatherCityName = false;
      autoLocate = false;
    };
  };
}
