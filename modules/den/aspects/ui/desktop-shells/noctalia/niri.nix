# Sensible keybinds
{
  den,
  lib,
  noctalia,
  ...
}: {
  noctalia.niri = {
    includes = [
      noctalia.entry
      den.aspects.ui.launchers.conflict-manager
    ];
    launcherProvider = "noctalia";

    niriSettings = {
      spawn-at-startup = [
        {
          command = ["noctalia"];
        }
      ];

      binds = let
        spawnNoctaliaCommand = args: {
          action.spawn =
            [
              "noctalia"
              "msg"
            ]
            ++ lib.splitString " " args;
        };

        commands = {
          "XF86MonBrightnessDown" = "brightness-down";
          "XF86MonBrightnessUp" = "brightness-up";

          "XF86AudioMute" = "volume-mute";
          "XF86AudioLowerVolume" = "volume-down";
          "XF86AudioRaiseVolume" = "volume-up";

          "Mod+S" = "panel-toggle control-center";
          "Mod+Comma" = "settings-toggle";
          "Mod+Space" = "panel-toggle launcher";

          "Mod+Shift+N" = "notification-clear-history";
          "Alt+Shift+B" = "bluetooth-toggle";
          "Alt+Shift+W" = "wifi-toggle";

          "Mod+A" = "caffeine-toggle";
          "Alt+Shift+L" = "session lock-and-suspend";
          "Mod+X" = "session shutdown";
        };
      in
        commands
        |> lib.mapAttrs (_: spawnNoctaliaCommand);
    };
  };
}
