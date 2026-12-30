{noctalia, ...}: {
  noctalia.settings.control_center = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.control_center.shortcuts = [
      {type = "wifi";}
      {type = "bluetooth";}
      {type = "nightlight";}
      {type = "notification";}
      {type = "caffeine";}
      {type = "power_profile";}
    ];
  };
}
