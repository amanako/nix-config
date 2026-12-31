{lib, ...}: {
  den.quirks.needsCorrectClock = {
    description = ''
      Names of the systemd services that must not start before the clock is right,
      e.g. as they store timestamps or download over HTTPS, where a wrong date makes
      certificates invalid. `basic.clock-sync-collector` makes them wait.

      A machine without a battery-backed clock, such as a Raspberry Pi, boots with a
      date in the past: that of the last shutdown, or the release date of systemd
      if it knows none. It stays wrong until a time server answers.

      Never add what looking up a time server depends on, such as the host's own
      DNS server: both would wait for each other until the timeout.
    '';

    type = lib.types.str;
  };
}
