{noctalia, ...}: {
  noctalia.bar.widgets = {
    includes = [noctalia.entry];

    hm.programs.noctalia.settings.widget = {
      network = {
        vpn_status = "both";
        show_vpn_label = true;
      };

      launcher = {
        custom_image_colorize = false;
      };

      "control-center" = {
        custom_image_colorize = false;
      };
    };
  };
}
