{noctalia, ...}: {
  noctalia.settings.backdrop = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.backdrop = {
      enabled = false;
      blur_intensity = 0.5;
      tint_intensity = 0.2;
    };
  };
}
