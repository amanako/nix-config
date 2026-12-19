{den, ...}: {
  den.aspects.isamu.fcitx5 = {
    includes = [
      den.aspects.utilities.fcitx5
      den.aspects.yasu.fcitx5.personal-settings
    ];

    fcitx5Settings = {pkgs, ...}: {
      addons = with pkgs; [
        fcitx5-gtk
      ];

      groups = [
        "us"
        "rs-alternatequotes"
        "rs-latinalternatequotes"
      ];
    };
  };
}
