{lib, ...}: {
  den.aspects.core.display-managers.ly = {
    description = "TUI display manager with a clean, console-based interface.";

    hostSettings = {
      batteryID = lib.mkOption {
        # One directory name under /sys/class/power_supply. Names come from
        # drivers (BAT0, CMB0, macsmc-battery, ps-controller-battery-aa:bb:…),
        # so only rule out what can't be one.
        type = lib.types.nullOr (lib.types.strMatching "[^/[:space:]]+");
        default = null;
        example = "BAT0";
        description = ''
          Kernel name of the battery whose charge ly shows, i.e. an entry of
          `/sys/class/power_supply` (list them with `ls /sys/class/power_supply`;
          `BAT0` or `BAT1` on most laptops). `null` shows no battery.

          It can't be derived: ly reads it on the running machine, while
          evaluation (and facter's report, which records no batteries) can't see
          it. A laptop with several batteries shows only this one.
        '';
      };
    };

    nixos = {host, ...}: let
      inherit (host.settings.core.display-managers.ly) batteryID;
      isLaptop = lib.attrByPath ["core" "hardware" "deviceType"] null host.settings == "laptop";
    in {
      warnings = lib.optional (isLaptop && batteryID == null) ''
        core.display-managers.ly: ${host.name} is a laptop but `batteryID` is unset, so ly shows no battery charge.
        Set it to an entry of `/sys/class/power_supply` (usually BAT0 or BAT1).'';

      services.displayManager.ly = {
        enable = true;
        settings =
          {
            animation = "matrix";
            animation_frame_delay = 5;

            asterisk = "*";
            blank_box = true;
            hide_borders = false;
            load = true;

            margin_box_h = 2;
            margin_box_v = 4;
            text_in_center = true;
            full_color = true;

            clear_password = true;
            default_input = "password";

            vi_mode = true;
            vi_default_mode = "insert";
          }
          // lib.optionalAttrs (batteryID != null) {
            battery_id = batteryID;
          };
      };
    };
  };
}
