{noctalia, ...}: {
  noctalia.settings.audio = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.audio = {
      enable_overdrive = true;
      enable_sounds = true;
      sound_volume = 0.5;
      volume_change_sound = "";
      notification_sound = "";
    };
  };
}
