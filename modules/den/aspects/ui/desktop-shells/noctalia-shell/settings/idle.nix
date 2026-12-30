{noctalia-shell, ...}: {
  noctalia-shell.settings.idle = {
    includes = [noctalia-shell.entry];

    hm.programs.noctalia-shell.settings.idle = {
      enabled = true;
      screenOffTimeout = 300;
      lockTimeout = 600;
      suspendTimeout = 600;
      fadeDuration = 10;
      screenOffCommand = "";
      lockCommand = "";
      suspendCommand = "";
      resumeScreenOffCommand = "";
      resumeLockCommand = "";
      resumeSuspendCommand = "";
      customCommands = "[]";
    };
  };
}
