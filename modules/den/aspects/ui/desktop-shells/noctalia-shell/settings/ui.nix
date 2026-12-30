{noctalia-shell, ...}: {
  noctalia-shell.settings.ui = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.ui = {
      fontDefaultScale = 1;
      fontFixedScale = 1;

      tooltipsEnabled = true;
      scrollbarAlwaysVisible = true;
      boxBorderEnabled = true;
      panelBackgroundOpacity = 0.8;
      translucentWidgets = true;
      panelsAttachedToBar = true;
      settingsPanelMode = "centered";
      settingsPanelSideBarCardStyle = false;
    };
  };
}
