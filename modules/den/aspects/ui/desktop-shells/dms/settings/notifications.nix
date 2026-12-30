{dms, ...}: {
  dms.notifications = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      notificationCompactMode = true;
      notificationOverlayEnabled = true;
      notificationPopupShadowEnabled = true;
      notificationPopupPrivacyMode = false;
      modalDarkenBackground = true;

      maxFprintTries = 15;

      notificationTimeoutLow = 5000;
      notificationTimeoutNormal = 5000;
      notificationTimeoutCritical = 0;

      notificationAnimationSpeed = 2;
      notificationCustomAnimationDuration = 400;
    };
  };
}
