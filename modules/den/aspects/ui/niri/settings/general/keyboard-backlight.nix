{
  lib,
  niri,
  ...
}: let
  inherit
    (lib)
    mkOption
    types
    ;
in {
  niri.binds.keyboard-backlight = {
    includes = [niri.entry];

    userSettings = {
      device = mkOption {
        type = types.nullOr lib.types.str;
        default = null;
        example = "asus::kbd_backlight";
        description = "Keyboard light device name. Can be obtained via `nix run nixpkgs#brightnessctl -- -l`.";
      };

      step = mkOption {
        type = types.ints.between 1 100;
        default = 10;
        example = 5;
        description = "Percentage of the maximum brightness each key press adds or removes, at least one hardware level.";
      };
    };

    hm = {
      user,
      pkgs,
      lib,
      ...
    }: let
      cfg = user.settings.niri.binds.keyboard-backlight;
    in
      lib.optionalAttrs (cfg.device != null) {
        programs.niri.settings.binds = let
          keyboardLightScriptPath = let
            brightnessCmd = lib.getExe pkgs.brightnessctl;
          in
            pkgs.writeTextFile rec {
              name = "keyboard-light";
              executable = true;
              destination = "/bin/${name}";
              text = ''
                #!${lib.getExe pkgs.nushell}
                def find_new_brightness [device: string, command: string, percent: int] {
                    let max_brightness = ^${brightnessCmd} --device $device max | into int
                    let step = [($max_brightness * $percent // 100), 1] | math max
                    let curr = ^${brightnessCmd} --device $device get | into int

                    match $command {
                        "increase" => ($curr + $step)
                        # Ensure command doesn't fail for negative values
                        "decrease" => ([ 0, ($curr - $step) ] | math max)
                        _ => {
                            print "Usage: ${name} <device> <increase|decrease> <percent>"
                            exit 1
                        }
                    }
                }

                def main [device: string, command: string, percent: int] {
                  find_new_brightness $device $command $percent | ^${brightnessCmd} --device $device set $in
                }
              '';
            };
          sh = cmd: {action.spawn-sh = cmd;};
          inherit (cfg) device step;
        in {
          "Alt+Up" = sh "${lib.getExe keyboardLightScriptPath} ${device} increase ${toString step}";
          "Alt+Down" = sh "${lib.getExe keyboardLightScriptPath} ${device} decrease ${toString step}";
        };
      };
  };
}
