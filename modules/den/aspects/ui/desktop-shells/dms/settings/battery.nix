{dms, ...}: {
  dms.settings.battery = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      acMonitorTimeout = 600;
      acLockTimeout = 600;
      acSuspendTimeout = 1200;
      acSuspendBehavior = 5;

      batteryMonitorTimeout = 300;
      batteryLockTimeout = 300;
      batterySuspendTimeout = 600;
      batterySuspendBehavior = 5;
      batteryChargeLimit = 90;
    };
  };
}
