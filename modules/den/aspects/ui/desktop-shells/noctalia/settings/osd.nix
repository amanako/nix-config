{noctalia, ...}: {
  noctalia.settings.osd = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.osd = {
      position = "top_right";
      position_vertical = "top_center";
      orientation = "horizontal";
      scale = 1.0;
      background_opacity = 1.0;
      offset_x = 20;
      offset_y = 8;

      kinds = {
        volume = true;
        brightness = true;
        wifi = true;
        bluetooth = true;
        power_profile = true;
        caffeine = true;
        nightlight = true;
        dnd = true;
        lock_keys = true;
        keyboard_layout = true;
        privacy = true;
      };
    };
  };
}
