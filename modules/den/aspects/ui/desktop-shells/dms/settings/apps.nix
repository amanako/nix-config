{dms, ...}: {
  dms.settings.apps = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      dwlShowAllTags = false;
      focusedWindowCompactMode = false;

      runningAppsCompactMode = true;
      runningAppsCurrentWorkspace = false;
      runningAppsGroupByApp = false;
      runningAppsCurrentMonitor = false;

      spotlightModalViewMode = "list";
      browserPickerViewMode = "list";
      appPickerViewMode = "list";
      appLauncherGridColumns = 4;

      launcherLogoMode = "os";
      launcherLogoColorOverride = "primary";

      dankLauncherV2Size = "compact";
      dankLauncherV2BorderEnabled = true;
      dankLauncherV2BorderThickness = 2;
      dankLauncherV2BorderColor = "outline";
      dankLauncherV2ShowFooter = true;
      dankLauncherV2UnloadOnClose = true;

      showLauncherButton = true;
      showWorkspaceSwitcher = true;
      showFocusedWindow = true;
      showSystemTray = true;
    };
  };
}
