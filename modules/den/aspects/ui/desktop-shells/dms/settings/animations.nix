{dms, ...}: {
  dms.settings.animations = {
    includes = [dms.entry];

    hm.programs.dank-material-shell.settings = {
      syncComponentAnimationSpeeds = false;

      popoutAnimationSpeed = 2;
      modalAnimationSpeed = 1;

      customAnimationDuration = 500;
      popoutCustomAnimationDuration = 150;
      modalCustomAnimationDuration = 150;

      enableRippleEffects = true;
    };
  };
}
