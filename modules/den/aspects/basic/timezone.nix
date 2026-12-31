{
  den,
  lib,
  ...
}: {
  den.aspects.basic.time = {
    description = ''
      The host's time zone, and services that wait for the right time.
    '';

    includes = [den.aspects.basic.clock-sync-collector];

    hostSettings = {
      timeZone = lib.mkOption {
        type = lib.types.str;
        default = "UTC";
        example = "Poland/Warsaw";
        description = "Define time zone.";
      };
    };

    nixos = {host, ...}: let
      cfg = host.settings.basic.time;
    in {
      time.timeZone = cfg.timeZone;
    };
  };
}
