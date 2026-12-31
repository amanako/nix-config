{dms, ...}: {
  dms.plugins.pomodoro = {
    includes = [dms.plugins.registry];

    hm.programs.dank-material-shell.plugins.dankPomodoroTimer.enable = true;
  };
}
