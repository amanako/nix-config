{noctalia-shell, ...}: {
  noctalia-shell.settings.appLauncher = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.appLauncher = {
      enableClipboardHistory = true;
      autoPasteClipboard = true;
      enableClipPreview = true;
      clipboardWrapText = true;
      enableClipboardSmartIcons = true;
      enableClipboardChips = true;
      position = "center";
      pinnedApps = [];
      sortByMostUsed = false;
      customLaunchPrefixEnabled = false;
      customLaunchPrefix = "";
      viewMode = "list";
      showCategories = true;
      iconMode = "native";
      showIconBackground = false;
      enableSettingsSearch = true;
      enableWindowsSearch = true;
      enableSessionSearch = true;
      ignoreMouseInput = false;
      screenshotAnnotationTool = "";
      overviewLayer = true;
      density = "comfortable";
    };
  };
}
