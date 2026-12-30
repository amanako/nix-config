{noctalia, ...}: {
  noctalia.settings.notification = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.notification = {
      enable_daemon = true;
      show_app_name = true;
      show_actions = true;
      position = "top_center";
      layer = "overlay";
      scale = 1.0;
      background_opacity = 0.85;
      offset_x = 20;
      offset_y = 10;
    };
  };
}
