{dms, ...}: {
  dms.bar.widgets = {
    includes = [dms.entry];

    hm = {
      lib,
      config,
      ...
    }: {
      programs.dank-material-shell.settings = {
        leftWidgets =
          [
            {
              id = "music";
              enabled = true;
              mediaSize = 2;
            }
            {
              id = "clock";
              enabled = true;
              clockCompactMode = true;
            }
            {
              id = "weather";
              enabled = true;
            }
          ]
          ++ lib.optional
          (config.programs.nix-monitor.enable or false)
          [
            {
              id = "nixMonitor";
            }
          ];
        centerWidgets = [
          "systemTray"
          "battery"
          "controlCenterButton"
          {
            id = "cpuUsage";
            enabled = true;
            minimumWidth = true;
          }
          {
            id = "memUsage";
            enabled = true;
            minimumWidth = true;
          }
        ];
        rightWidgets = [
          "workspaceSwitcher"
          "launcherButton"
        ];
      };
    };
  };
}
