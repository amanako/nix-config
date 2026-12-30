{dms, ...}: {
  dms.plugins.pomodoro = {
    # It brings the registry the plugin comes from.
    includes = [dms.plugins.general];

    hm.programs.dank-material-shell.plugins.dankPomodoroTimer.enable = true;
  };
}
