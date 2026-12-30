{
  amanako,
  den,
  dms,
  ...
}: {
  dms.niri = {
    includes = [
      dms.entry
      den.aspects.ui.launchers.conflict-manager
    ];
    launcherProvider = "dms";

    niriSettings = {
      host,
      user,
      config,
      lib,
      ...
    }: let
      cursorSettings = lib.attrByPath ["niri" "other"] {} user.settings;

      colors =
        if
          amanako.lib.includesAspect {
            inherit host;
            entity = user;
          }
          den.aspects.extra.stylix
        then config.lib.stylix.colors.withHashtag
        else {
          base03 = "#948f99";
          base08 = "#f2b8b5";
          base0D = "#d0bcff";
          base0E = "#4f378b";
        };
    in {
      recent-windows.highlight = {
        corner-radius = 12;
        active-color = colors.base0E;
        urgent-color = colors.base08;
      };

      layout = {
        background-color = "transparent";

        border = {
          width = 2;
          active.color = colors.base0D;
          inactive.color = colors.base03;
          urgent.color = colors.base08;
        };

        shadow.color = "#00000070";

        gaps = 6;

        focus-ring.width = 2;

        tab-indicator = {
          active.color = colors.base0D;
          inactive.color = colors.base03;
          urgent.color = colors.base08;
        };

        insert-hint.display.color = "${colors.base0D}80";
      };

      cursor =
        {
          size = 28;
          hide-when-typing = true;
          hide-after-inactive-ms = 4004;
        }
        // lib.optionalAttrs ((cursorSettings.cursorName or null) != null) {
          theme = cursorSettings.cursorName;
        };

      window-rules = [
        {
          geometry-corner-radius = {
            top-left = 12.0;
            top-right = 12.0;
            bottom-left = 12.0;
            bottom-right = 12.0;
          };
          clip-to-geometry = true;
          tiled-state = true;
          draw-border-with-background = false;
        }
        {
          geometry-corner-radius = {
            top-left = 12.0;
            top-right = 12.0;
            bottom-left = 12.0;
            bottom-right = 12.0;
          };
          matches = [{app-id = "^org.gnome$";}];
          draw-border-with-background = false;
          clip-to-geometry = true;
        }
        {
          matches = [{app-id = "^org.quickshell$";}];
          open-floating = true;
        }
        {
          matches = [{is-active = false;}];
          opacity = 0.7;
        }
      ];
      binds = let
        spawnDMSCommand = args: {
          action.spawn =
            [
              "dms"
              "ipc"
              "call"
            ]
            ++ lib.splitString " " args;
        };
        binds = {
          "Super+Alt+L" = "lock lock";
          "Super+X" = "powermenu toggle";
          "Alt+V" = "clipboard toggle";
          "Alt+P" = "color-picker toggle";
          "Mod+Alt+N" = "notifications open";
          "Mod+Comma" = "settings focusOrToggle";
          "Mod+D" = "dash toggle";
          "Mod+M" = "processlist focusOrToggle";
          "Mod+P" = "notepad toggle";
          "Mod+S" = "control-center toggle";
          "Mod+A" = "inhibit toggle";
          "Mod+Space" = "spotlight toggle";
          "Mod+W" = "welcome page 2";
          "XF86AudioMute" = "audio mute";
          "XF86AudioMicMute" = "audio micmute";
          "XF86AudioLowerVolume" = "audio decrement 5";
          "XF86AudioRaiseVolume" = "audio increment 5";
          "XF86MonBrightnessDown" = "brightness decrement 5";
          "XF86MonBrightnessUp" = "brightness increment 5";
        };
      in
        binds
        |> lib.mapAttrs (_: spawnDMSCommand);
    };
  };
}
