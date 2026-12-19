{den, ...}: {
  den.aspects.yasu.fcitx5 = {
    includes = [
      den.aspects.utilities.fcitx5.mozc
      den.aspects.yasu.fcitx5.personal-settings
    ];

    # Reference: https://wiki.nixos.org/wiki/Fcitx5#Configuration
    # Groups are selected from the catalog in settings-collector
    fcitx5Settings = {
      groups = [
        "us"
        "rs-latinalternatequotes"
        "rs-alternatequotes"
      ];
    };
  };
}
