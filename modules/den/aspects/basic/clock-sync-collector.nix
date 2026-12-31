{
  den,
  lib,
  ...
}: {
  den.aspects.basic.clock-sync-collector = {
    partOf = den.aspects.basic.time;

    description = ''
      Start the services that need the right time (the `needsCorrectClock` quirk)
      only once the clock is synchronized.
    '';

    # Last known time. Without it a machine that has no battery-backed clock
    # boots with the release date of systemd.
    persistHost.directories = ["/var/lib/systemd/timesync"];

    nixos = {
      needsCorrectClock,
      config,
      ...
    }: {
      systemd.services = lib.mkIf (needsCorrectClock != []) (lib.mkMerge [
        (lib.genAttrs needsCorrectClock (_: {
          after = ["time-sync.target"];
          wants = ["time-sync.target"];
        }))
        {
          # `time-sync.target` alone doesn't wait for anything. Systemd has a
          # service for that, which NixOS leaves out.
          wait-for-clock-sync = {
            description = "Wait until the system clock is synchronized";
            wantedBy = ["time-sync.target"];
            before = ["time-sync.target"];
            serviceConfig = {
              Type = "oneshot";
              RemainAfterExit = true;
              ExecStart = "${config.systemd.package}/lib/systemd/systemd-time-wait-sync";
              # Without network the services start anyway, with the time there is.
              TimeoutStartSec = "30s";
            };
          };
        }
      ]);
    };
  };
}
