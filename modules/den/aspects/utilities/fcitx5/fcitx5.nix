{den, ...}: {
  den.aspects.utilities.fcitx5 = {
    description = "Input method framework with Wayland support.";

    includes = [
      den.aspects.utilities.fcitx5.settings-collector
    ];

    niriSettings = {
      spawn-at-startup = [
        {
          command = ["fcitx5"];
        }
      ];
    };

    hm = {
      home.sessionVariables = {
        GTK_IM_MODULE = "fcitx5";
        QT_IM_MODULE = "fcitx5";
      };

      i18n.inputMethod = {
        enable = true;
        type = "fcitx5";
      };
    };
  };
}
